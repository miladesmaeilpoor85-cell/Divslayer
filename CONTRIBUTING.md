# Contributing to Divslayer | راهنمای مشارکت در دیوکش

Thank you for your interest in contributing to **Divslayer**. By submitting a Pull Request or contribution to this repository, you agree to the terms below (resolves #1).

---

## 1. Developer Certificate of Origin (DCO)

All commits **must** include a `Signed-off-by` trailer certifying the Developer Certificate of Origin (DCO 1.1), confirming that you have the right to submit your work under the project's licensing terms:

```text
Signed-off-by: Your Name <your.email@example.com>
```

You can add this automatically when committing with Git:

```bash
git commit -s -m "your commit message"
```

Pull Requests with unsigned commits will not be accepted.

---

## 2. Dual-Licensing Terms

Divslayer uses a dual-licensing model as documented in `REUSE.toml`:

- **Source Code & Tooling (`MIT`):** Game scripts (`scripts/**`), tests (`tests/**`), build/QA tools (`tools/**`), CI workflows (`.github/**`), and project configuration files are licensed under the **MIT License**. Contributions to code and tooling are submitted under the MIT License.
- **Proprietary Game Assets (`All Rights Reserved` / `LicenseRef-Divslayer-Assets`):** Original Divslayer art, audio, narrative, and proprietary game assets remain **All Rights Reserved** and may not be redistributed, sublicensed, or used commercially outside Divslayer without explicit written permission.
- **Third-Party Assets & Addons (`CC0-1.0` / `MIT`):** Approved third-party assets and addons retain their respective documented SPDX licenses (such as `CC0-1.0` or `MIT`) as recorded in `REUSE.toml`.

### Asset & Quarantine Policy

- Do **not** commit third-party, copyleft (`CC-BY-SA`, `GPL`), non-commercial, redistribution-restricted, unverified, or generative-AI assets without prior maintainer approval and verified SPDX provenance.
- Never include signing keys, keystores, credentials, private receipts, or personal data in any commit or Pull Request.

---

## 3. Continuous Integration (CI) Requirements

All Pull Requests must pass **every required CI check** before review and merge, including:

1. Linting and static analysis (`gdlint`, formatting, and project checks).
2. Automated unit, integration, and headless gameplay tests.
3. REUSE / license compliance checks (`REUSE.toml`).
4. Android build and QA smoke checks where applicable.

---

## 4. Pull Request Workflow

1. Fork the repository and create a topic branch from `main`.
2. Ensure all commits are signed off (`git commit -s`).
3. Verify tests and linters pass locally and in GitHub Actions CI.
4. Reference the relevant Issue(s) in your PR description (e.g., `Refs #1`).
5. Read `CODE_OF_CONDUCT.md` and `SECURITY.md` before participating.
