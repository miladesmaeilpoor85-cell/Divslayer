#!/usr/bin/env bash
# Run the complete touch test; only a verified transport loss can earn one
# fresh attempt. Never replay a tap against an uncertain view or save.
set -euo pipefail

qa_script="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/android-qa-touch-emulator.sh"
out=build/android
package=com.example.divslayer.qa
mkdir -p "$out"

run_attempt() {
  local attempt="$1"
  # Preserve the script's real exit status, independently of tee.
  bash "$qa_script" 2>&1 | tee "$out/transport-attempt-$attempt.log"
  local -a codes=("${PIPESTATUS[@]}")
  if (( codes[0] != 0 )); then return "${codes[0]}"; fi
  return "${codes[1]}"
}

transport_error() {
  grep -Eqi 'device offline|no devices/emulators found|device [^[:space:]]+ not found|transport (is )?(offline|closed)' "$@"
}

if run_attempt 1; then exit 0; else first_status=$?; fi
first_log="$out/transport-attempt-1.log"
# Do not hide a genuine app or visual rejection even if its device drops later.
if grep -Eqi 'Android runtime reported a fatal|SCRIPT ERROR:|Parse Error:|FATAL EXCEPTION|Fatal signal|SIGSEGV|::error::|invalid PNG signature|not a PNG image|unsupported screenshot PNG|Title-menu baseline unexpectedly|Touch did not reveal|No bounded stamina drop' "$first_log"; then
  exit "$first_status"
fi
state="$(timeout 10s adb get-state 2>&1 || true)"
if ! transport_error <<< "$state" && ! transport_error "$first_log"; then
  echo "Android QA failed without a confirmed ADB transport loss; no input is retried."
  exit "$first_status"
fi

if [[ "${GITHUB_ACTIONS:-}" != true ]]; then
  echo "Android QA recovery is limited to the disposable GitHub CI emulator."
  exit "$first_status"
fi
echo "::warning::ADB transport lost. Checking recovery before a single clean QA retry."
timeout 10s adb reconnect offline || true
# Keep the reconnect time bounded; never clear data on a phone or unknown device.
if ! timeout 45s adb wait-for-device; then exit "$first_status"; fi
serial="$(timeout 10s adb get-serialno | tr -d '\r')"
if [[ ! "$serial" =~ ^emulator-[0-9]+$ ]]; then
  echo "::error::QA recovery found no disposable emulator."
  exit "$first_status"
fi
# Pin the recovered emulator for the reset and the entire second attempt.
export ANDROID_SERIAL="$serial"
if [[ "$(timeout 10s adb get-state | tr -d '\r')" != device ]]; then exit "$first_status"; fi
timeout 15s adb shell am force-stop "$package"
timeout 20s adb shell pm clear "$package" | tr -d '\r' | grep -Fx Success
# Do not let incomplete screenshots or checksums from attempt 1 count as
# evidence. Keep them separately for debugging. The new script reinstalls the
# synthetic checkpoint and must earn every screenshot verdict again.
mkdir -p "$out/transport-first-evidence"
shopt -s nullglob
for f in "$out"/emulator-* "$out"/screenshot-sha256.txt; do
  if [[ -f "$f" ]]; then mv -- "$f" "$out/transport-first-evidence/"; fi
done
if run_attempt 2; then exit 0; else exit "$?"; fi
