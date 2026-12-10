#!/usr/bin/env bash
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "${GITHUB_EVENT_NAME:-}" = workflow_dispatch
work="${DIVSLAYER_UPGRADE_DIR:?prepare the isolated old/new pair first}"
pkg=com.example.divslayer.upgrade.qa
img=.github/scripts/android-qa-image.py
out=build/android-upgrade-evidence
mkdir "$out"
exec > >(tee "$out/result.txt") 2>&1
mapfile -t attached < <(timeout 10s adb devices | awk '$2=="device" {print $1}')
test "${#attached[@]}" = 1
[[ "${attached[0]}" =~ ^emulator-[0-9]+$ ]]
adb_() { timeout 35s adb -s "${attached[0]}" "$@"; }
test "$(adb_ shell getprop ro.build.version.sdk | tr -d '\r')" = 35
test "$(adb_ shell getprop ro.product.cpu.abi | tr -d '\r')" = x86_64
if adb_ shell pm path "$pkg" | grep -q '^package:'; then
  echo 'Refusing non-fresh upgrade QA package.'
  exit 1
fi
printf 'Android API 35 (x86_64) migration pair\n'
cat "$work/inputs.txt"
( cd "$work" && sha256sum old.apk new.apk fixture/save.json )
cmp "$work/old.signer" "$work/new.signer"
printf 'QA signer SHA256: '; cat "$work/old.signer"
apk_identity() {
  local side="$1" code="$2" path
  adb_ shell dumpsys package "$pkg" | grep -E "versionCode=$code[[:space:]]"
  path="$(adb_ shell pm path "$pkg" | tr -d '\r' | sed -n 's/^package://p' | head -1)"
  [[ "$path" == */base.apk ]]
  test "$(adb_ shell sha256sum "$path" | cut -d' ' -f1)" = "$(sha256sum "$work/$side.apk" | cut -d' ' -f1)"
  adb_ shell run-as "$pkg" id -u | tr -d '\r' > "$work/$side.uid"
}
same_save() {
  adb_ exec-out run-as "$pkg" cat files/save.json | cmp -s "$work/fixture/save.json" -
  adb_ exec-out run-as "$pkg" cat files/settings.json | cmp -s "$work/fixture/settings.json" -
  adb_ shell -T "run-as $pkg sh -c 'test ! -e files/save.json.bak'"
}
focus() {
  local line
  line="$(adb_ shell dumpsys window | awk '/^[[:space:]]*mCurrentFocus=/{print; exit}')"
  [[ "$line" == *" $pkg/"* && "$line" != *"Application Not Responding"* ]]
}
capture() {
  local destination="$1" w h
  adb_ exec-out screencap -p > "$work/frame.png" || return
  read -r w h < <(python3 "$img" size "$work/frame.png") || return
  python3 "$img" validate-frame "$work/frame.png" "$w" "$h" || return
  [[ "$w" -gt "$h" ]] || return
  mv "$work/frame.png" "$destination"
}
timeout 150s adb -s "${attached[0]}" install --no-streaming "$work/old.apk"
apk_identity old 101
adb_ shell -T "run-as $pkg sh -c 'mkdir -p files && test ! -e files/save.json && test ! -e files/save.json.bak && test ! -e files/settings.json'"
# Negative visual control on the old build before staging any QA files.
adb_ shell am start -n "$pkg/com.godot.game.GodotAppLauncher"
for attempt in {1..20}; do
  sleep 3
  if focus && capture "$out/no-save-title.png"; then break; fi
done
test -s "$out/no-save-title.png"
if python3 "$img" continue "$out/no-save-title.png"; then
  echo 'Unexpected Continue without a save.'
  exit 1
fi
read -r w h < <(python3 "$img" size "$out/no-save-title.png")
focus
adb_ shell input touchscreen tap "$((w * 767 / 1000))" "$((h * 685 / 1000))"
for attempt in {1..12}; do
  sleep 2
  if focus && capture "$work/possible-class.png" &&
     python3 "$img" class-select "$out/no-save-title.png" "$work/possible-class.png"; then
    mv "$work/possible-class.png" "$out/no-save-class.png"
    break
  fi
done
test -s "$out/no-save-class.png"
adb_ shell am force-stop "$pkg"
adb_ shell -T "run-as $pkg sh -c 'test ! -e files/save.json && test ! -e files/save.json.bak'"
echo DIVSLAYER_ANDROID_UPGRADE_NO_SAVE_VISUAL_PASS
for file in save.json settings.json; do
  adb_ shell -T "run-as $pkg sh -c 'cat > files/$file'" < "$work/fixture/$file"
done
same_save
adb_ shell am force-stop "$pkg"
timeout 150s adb -s "${attached[0]}" install -r --no-streaming "$work/new.apk"
apk_identity new 102
cmp "$work/old.uid" "$work/new.uid"
test -z "$(adb_ shell pidof "$pkg" || true)"
same_save
echo DIVSLAYER_ANDROID_UPGRADE_BYTES_PASS
adb_ shell am start -n "$pkg/com.godot.game.GodotAppLauncher"
for attempt in {1..20}; do
  sleep 3
  if focus && capture "$work/possible-title.png" && python3 "$img" continue "$work/possible-title.png"; then
    mv "$work/possible-title.png" "$out/title.png"
    break
  fi
done
test -s "$out/title.png"
same_save
read -r w h < <(python3 "$img" size "$out/title.png")
focus
adb_ shell input tap "$((w * 760 / 1000))" "$((h * 605 / 1000))"
for attempt in {1..20}; do
  sleep 2
  if focus && adb_ exec-out run-as "$pkg" cat files/save.json.bak | cmp -s "$work/fixture/save.json" -; then
    if adb_ exec-out run-as "$pkg" cat files/save.json > "$work/after.json" &&
       python3 .github/scripts/android-qa-upgrade-compare.py "$work/fixture/save.json" "$work/after.json" &&
       capture "$work/possible-resume.png" && ! python3 "$img" continue "$work/possible-resume.png"; then
      mv "$work/possible-resume.png" "$out/resumed.png"
      break
    fi
  fi
done
test -s "$out/resumed.png"
focus
echo DIVSLAYER_ANDROID_UPGRADE_CONTINUE_PASS
# No-input control. A valid tap resumed the old campaign but must not cross the gate.
sleep 2
focus
adb_ exec-out run-as "$pkg" cat files/save.json > "$work/pre-swipe.json"
python3 .github/scripts/android-qa-upgrade-compare.py "$work/fixture/save.json" "$work/pre-swipe.json"
read -r w h < <(python3 "$img" size "$out/resumed.png")
# Same real touchscreen primitive used by the stock Hom swipe: DOWN, MOVE and UP.
# Movement is proven by the authored map transition saved by the game, not a random pixel diff.
adb_ shell input touchscreen swipe "$((w * 145 / 1000))" "$((h * 766 / 1000))" "$((w * 305 / 1000))" "$((h * 766 / 1000))" 1350
for attempt in {1..14}; do
  sleep 2
  if focus && adb_ exec-out run-as "$pkg" cat files/save.json > "$work/after-swipe.json" &&
     python3 .github/scripts/android-qa-upgrade-compare.py "$work/fixture/save.json" "$work/after-swipe.json" --forest &&
     capture "$out/after-swipe.png"; then break; fi
done
test -s "$out/after-swipe.png"
sha256sum "$out/"*.png > "$out/screenshot-sha256.txt"
echo DIVSLAYER_ANDROID_UPGRADE_ROUTE_PASS
