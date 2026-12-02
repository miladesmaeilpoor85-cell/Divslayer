#!/usr/bin/env python3
"""Verify the runtime marker from each matched Beehave Android APK."""
from __future__ import annotations

import re
import subprocess
import sys
import time
from pathlib import Path

PACKAGE = sys.argv[1]
MARKER = sys.argv[2]
LOG_PATH = Path(sys.argv[3])
FATAL_MARKERS = (
    "FATAL EXCEPTION",
    "Fatal signal",
    "SIGSEGV",
    "SCRIPT ERROR:",
    "Parse Error:",
    "BEEHAVE_POC_FAIL",
    "BEEHAVE_BASELINE_FAIL",
)


def adb(*args: str, timeout: int = 20) -> str:
    result = subprocess.run(
        ["adb", *args],
        capture_output=True,
        text=True,
        check=False,
        timeout=timeout,
    )
    return result.stdout + result.stderr


def app_pids() -> set[str]:
    output = adb("shell", "pidof", PACKAGE)
    return set(re.findall(r"\b\d+\b", output))


def is_app_line(line: str, pids: set[str]) -> bool:
    if PACKAGE in line:
        return True
    match = re.search(r"\(\s*(\d+)\)", line)
    return bool(match and match.group(1) in pids)


def main() -> int:
    LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(1, 41):
        log = adb("logcat", "-d", "-v", "time", timeout=30)
        LOG_PATH.write_text(log, encoding="utf-8")
        if MARKER in log:
            print(MARKER)
            return 0
        pids = app_pids()
        fatal = [
            line for line in log.splitlines()
            if is_app_line(line, pids)
            and any(token in line for token in FATAL_MARKERS)
        ]
        if fatal:
            print("Beehave Android app-process failure:", file=sys.stderr)
            print("\n".join(fatal[-30:]), file=sys.stderr)
            return 1
        print(f"Waiting for {PACKAGE} marker ({attempt}/40)...", flush=True)
        time.sleep(2)

    print(f"Runtime marker not seen for {PACKAGE}.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
