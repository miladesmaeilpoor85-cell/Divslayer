"""Fail-closed policy for Android package creation and uploads; no build or network."""
from copy import deepcopy
from pathlib import Path
import re
import unittest
import yaml

ROOT = Path(__file__).resolve().parents[1]
PRIVATE = "github.event.repository.private == true"
PRIVATE_ANDROID_JOBS = {
    ("android-qa-apk.yml", "export-android-qa"),
    ("mage-cast-android-runtime.yml", "mage-cast-runtime"),
    ("beehave-4.7.2-poc.yml", "android-size-and-runtime"),
    ("limboai-compatibility.yml", "godot-android-probe"),
    ("android-release.yml", "build-android-release"),
}
APK_PATH = re.compile(r"\.(?:apk|aab)(?:\s|$)", re.IGNORECASE)


def load_workflows(root=ROOT):
    return {p.name: yaml.load(p.read_text(encoding="utf-8"), Loader=yaml.BaseLoader)
            for p in (root / ".github/workflows").glob("*.yml")}


def policy_errors(workflows):
    errors = []
    for filename, job_name in sorted(PRIVATE_ANDROID_JOBS):
        job = workflows.get(filename, {}).get("jobs", {}).get(job_name)
        if job is None or job.get("if") != PRIVATE:
            errors.append(f"{filename}/{job_name}: missing exact private-only job guard")
    for filename, workflow in workflows.items():
        for job_name, job in workflow.get("jobs", {}).items():
            for step in job.get("steps", []):
                where = f"{filename}/{job_name}/{step.get('name', '<unnamed>')}"
                if "actions/upload-artifact@" in step.get("uses", ""):
                    paths = step.get("with", {}).get("path", "")
                    # Reject any direct APK/AAB output or a broad build-directory upload.
                    packages = APK_PATH.search(paths) or any(line.strip().startswith("build/") for line in paths.splitlines())
                    if packages:
                        if job.get("if") != PRIVATE:
                            errors.append(where + ": public package upload job")
                        if step.get("if") not in {PRIVATE + " && " + status for status in ("success()", "failure()", "always()")}:
                            errors.append(where + ": public package upload step")
                    # Non-Android static reports remain available; they do not contain a package.
                if "gh release create" in step.get("run", ""):
                    if job.get("if") != PRIVATE or step.get("if") != PRIVATE + " && inputs.create_draft_release == true":
                        errors.append(where + ": release creation lacks exact private-only opt-in")
                    if "--draft" not in step["run"]:
                        errors.append(where + ": release must remain draft")
    release = workflows.get("android-release.yml", {})
    opt = release.get("on", {}).get("workflow_dispatch", {}).get("inputs", {}).get("create_draft_release", {})
    if opt.get("default") != "false":
        errors.append("android-release.yml: draft release must default off")
    denial = release.get("jobs", {}).get("reject-public-release", {})
    if denial.get("if") != "github.event.repository.private != true" or not any("exit 1" in s.get("run", "") for s in denial.get("steps", [])):
        errors.append("android-release.yml: no explicit public rejection before secrets")
    if denial.get("environment") or denial.get("env") or denial.get("permissions") or any(s.get("uses") or s.get("env") or "secrets." in s.get("run", "") for s in denial.get("steps", [])):
        errors.append("android-release.yml: public rejection must not obtain signing secrets")
    return errors


class AndroidArtifactPrivacy(unittest.TestCase):
    def setUp(self):
        self.workflows = load_workflows()

    def test_exact_workflow_policy(self):
        self.assertEqual(policy_errors(self.workflows), [])

    def test_all_known_apk_bearing_steps_are_checked(self):
        found = [(f, j, s) for f, w in self.workflows.items() for j, job in w.get("jobs", {}).items()
                 for s in job.get("steps", []) if "actions/upload-artifact@" in s.get("uses", "") and APK_PATH.search(s.get("with", {}).get("path", ""))]
        self.assertGreaterEqual(len(found), 7)
        for f, j, s in found:
            with self.subTest(workflow=f, job=j, step=s["name"]):
                mutated = deepcopy(self.workflows)
                match = next(x for x in mutated[f]["jobs"][j]["steps"] if x.get("name") == s["name"])
                match["if"] = "always()"
                self.assertTrue(any("public package upload step" in x for x in policy_errors(mutated)))

    def test_job_bypass_is_rejected(self):
        for f, j in PRIVATE_ANDROID_JOBS:
            with self.subTest(workflow=f, job=j):
                mutated = deepcopy(self.workflows)
                mutated[f]["jobs"][j]["if"] = PRIVATE + " || success()"
                self.assertTrue(any("missing exact private-only job guard" in x for x in policy_errors(mutated)))

    def test_new_unprotected_upload_is_rejected(self):
        mutated = deepcopy(self.workflows)
        mutated["godot-ci.yml"]["jobs"]["preflight"]["steps"].append({
            "name": "unapproved package", "uses": "actions/upload-artifact@v4", "with": {"path": "build/mobile/"}})
        self.assertTrue(any("unapproved package" in x for x in policy_errors(mutated)))

    def test_unguarded_draft_release_and_default_on_are_rejected(self):
        mutated = deepcopy(self.workflows)
        mutated["android-release.yml"]["on"]["workflow_dispatch"]["inputs"]["create_draft_release"]["default"] = "true"
        step = next(s for s in mutated["android-release.yml"]["jobs"]["build-android-release"]["steps"] if "gh release create" in s.get("run", ""))
        step["if"] = "inputs.create_draft_release == true"
        self.assertTrue(any("default off" in x for x in policy_errors(mutated)))
        self.assertTrue(any("release creation lacks" in x for x in policy_errors(mutated)))

    def test_public_rejection_cannot_read_secrets(self):
        mutated = deepcopy(self.workflows)
        mutated["android-release.yml"]["jobs"]["reject-public-release"]["environment"] = "android-release-prod"
        self.assertTrue(any("must not obtain signing secrets" in x for x in policy_errors(mutated)))

if __name__ == "__main__":
    unittest.main()
