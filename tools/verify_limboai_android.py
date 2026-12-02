#!/usr/bin/env python3
"""Wait for the LimboAI smoke-test marker in Android logcat."""
from __future__ import annotations

import subprocess
import sys
import time
from pathlib import Path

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


def main() -> int:
    LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(1, 41):
        result = subprocess.run(
            ["adb", "logcat", "-d", "-v", "time"],
            check=False,
            capture_output=True,
            text=True,
            timeout=30,
        )
        log = result.stdout + result.stderr
        LOG_PATH.write_text(log, encoding="utf-8")
        if MARKER in log:
            print(MARKER)
            return 0
        fatal = [line for line in log.splitlines() if any(token in line for token in FATAL_MARKERS)]
        if fatal:
            print("LimboAI Android fatal/plugin errors detected:", file=sys.stderr)
            print("\n".join(fatal[-40:]), file=sys.stderr)
            return 1
        print(f"Waiting for LimboAI Android probe marker ({attempt}/40)...", flush=True)
        time.sleep(2)
    print("LimboAI Android probe marker was not emitted within 80 seconds.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
