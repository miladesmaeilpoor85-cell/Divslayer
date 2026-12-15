#!/usr/bin/env bash
# The emulator-runner action invokes each script line with /bin/sh.
# Keep the loop and Bash-specific options in this dedicated Bash file.
set -euo pipefail

mkdir -p artifacts/beehave/android
adb start-server
timeout 120s adb wait-for-device

for variant in baseline beehave; do
  if [[ "$variant" == "baseline" ]]; then
    package="org.divslayer.beehave.baseline"
    marker="BEEHAVE_BASELINE_RESULT="
  else
    package="org.divslayer.beehave.probe"
    marker="BEEHAVE_POC_RESULT="
  fi

  echo "Testing $variant Android POC ($package)"
  adb logcat -c
  timeout 240s adb install -r "build/beehave/$variant.apk"
  timeout 60s adb shell am start -W -n "$package/com.godot.game.GodotAppLauncher"
  python3 tools/verify_beehave_android.py "$package" "$marker" "artifacts/beehave/android/$variant-logcat.txt"
  timeout 30s adb shell dumpsys activity activities > "artifacts/beehave/android/$variant-activity.txt"
  timeout 30s adb shell am force-stop "$package"
  timeout 30s adb uninstall "$package"
done

echo "BEEHAVE_MATCHED_ANDROID_PASS"
