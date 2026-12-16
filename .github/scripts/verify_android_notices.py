"""Verify direct and exact third-party notice entries in a Divslayer APK."""
import argparse
import hashlib
from pathlib import Path
from zipfile import ZipFile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("apk", type=Path)
parser.add_argument("repo", type=Path)
parser.add_argument("notices", type=Path)
args = parser.parse_args()
expected = args.notices.read_text().splitlines()
if len(expected) != len(set(expected)) or not expected:
    raise SystemExit("Empty or duplicate notice manifest")
passed = 0
with ZipFile(args.apk) as archive:
    names = archive.namelist()
    if "AndroidManifest.xml" not in names:
        raise SystemExit("Not an APK: AndroidManifest.xml missing")
    for path in expected:
        apk_path = "assets/" + path
        if names.count(apk_path) != 1:
            print("MISSING OR DUPLICATE:", apk_path)
            continue
        actual = hashlib.sha256(archive.read(apk_path)).hexdigest()
        expected_hash = hashlib.sha256((args.repo / path).read_bytes()).hexdigest()
        if actual != expected_hash:
            print("DIFFERENT:", apk_path)
            continue
        passed += 1
        print("PASS:", apk_path)
print(f"{passed}/{len(expected)} byte-identical notices")
raise SystemExit(passed != len(expected))
