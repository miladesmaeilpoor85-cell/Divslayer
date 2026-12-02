#!/usr/bin/env python3
"""Wait for the LimboAI smoke-test marker and scope fatal checks to the app process."""
from __future__ import annotations

import re
import subprocess
import sys
import time
from pathlib import Path

PACKAGE = "org.divslayer.limboai.probe"
MARKER = "LIMBOAI_PROBE_OK version=1.8.1 godot=4.7.2 action=executed"
FATAL_MARKERS = (
    "FATAL EXCEPTION",
    "Fatal signal",
    "SIGSEGV",
    "SCRIPT ERROR:",
    "Parse Error:",
    "LIMBOAI_PROBE_MISSING",
    "LIMBOAI_PROBE_TASK_DID_NOT_RUN",
)
LOG_PATH = Path("artifacts/limboai/android-logcat.txt")


def app_pids() -> set[str]:
    try:
        result = subprocess.run(
            ["adb", "shell", "pidof", PACKAGE],
            check=False,
            capture_output=True,
            text=True,
            timeout=10,
        )
    except (OSError, subprocess.TimeoutExpired):
        return set()
    return set(re.findall(r"\b\d+\b", result.stdout))


def is_app_line(line: str, pids: set[str]) -> bool:
    # Android system services can crash under a slow TCG emulator. Only fail
    # when the line belongs to the Godot package or to a currently live app PID.
    if PACKAGE in line:
        return True
    match = re.search(r"\(\s*(\d+)\)", line)
    return bool(match and match.group(1) in pids)


def main() -> int:
    LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(1, 121):
        try:
            result = subprocess.run(
                ["adb", "logcat", "-d", "-v", "time"],
                check=False,
                capture_output=True,
                text=True,
                timeout=30,
            )
        except (OSError, subprocess.TimeoutExpired) as exc:
            print(f"ADB logcat unavailable on attempt {attempt}: {exc}", flush=True)
            time.sleep(2)
            continue
        log = result.stdout + result.stderr
        LOG_PATH.write_text(log, encoding="utf-8")
        if MARKER in log:
            print(MARKER)
            return 0
        pids = app_pids()
        fatal = [
            line for line in log.splitlines()
            if is_app_line(line, pids) and any(token in line for token in FATAL_MARKERS)
        ]
        if fatal:
            print("LimboAI app-process fatal/plugin errors detected:", file=sys.stderr)
            print("\n".join(fatal[-40:]), file=sys.stderr)
            return 1
        print(f"Waiting for LimboAI Android probe marker ({attempt}/120)...", flush=True)
        time.sleep(2)
    print("LimboAI Android probe marker was not emitted within 240 seconds.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
