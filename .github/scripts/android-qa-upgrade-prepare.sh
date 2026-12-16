#!/usr/bin/env bash
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "${GITHUB_EVENT_NAME:-}" = workflow_dispatch
base=afbf2f6ec2a677e7e9da33a1cc817fd21a0fb3b7
project="$(pwd)"
work=$(mktemp -d "$RUNNER_TEMP/divslayer-upgrade.XXXXXX")
mkdir "$work/fixture"
git -c credential.helper= fetch --no-tags --depth=1 "https://github.com/miladesmaeilpoor85-cell/Divslayer.git" "$base"
test "$(git rev-parse FETCH_HEAD)" = "$base"
git worktree add --detach "$work/old" "$base"
git worktree add --detach "$work/new" HEAD
printf 'old=%s\ncandidate=%s\n' "$base" "$(git rev-parse HEAD)" > "$work/inputs.txt"
for spec in old:101 new:102; do
  side="${spec%:*}" ; version="${spec#*:}" ; dir="$work/$side"
  preset="$dir/export_presets.cfg"
  cp "$dir/ci/android-qa-export-presets.cfg" "$preset"
  grep -Fxq 'package/unique_name="com.example.divslayer.qa"' "$preset"
  grep -Fxq 'version/code=1' "$preset"
  sed -i -e 's/^package\/unique_name=.*/package\/unique_name="com.example.divslayer.upgrade.qa"/' \
         -e "s/^version\/code=.*/version\/code=$version/" "$preset"
  grep -Fxq "version/code=$version" "$preset"
  grep -Fxq 'package/unique_name="com.example.divslayer.upgrade.qa"' "$preset"
  timeout 480 godot --headless --editor --path "$dir" --quit > "$work/import-$side.txt" 2>&1
  timeout 480 godot --headless --path "$dir" --export-debug "Android QA" "$work/$side.apk" > "$work/export-$side.txt" 2>&1
  if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script|ERROR: Failed to create an autoload' "$work/"{import,export}"-$side.txt"; then
    echo "::error::Upgrade QA import/export encountered a script error ($side)." ; exit 1
  fi
  test -s "$work/$side.apk"
  aapt="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS/aapt"
  apksigner="$ANDROID_HOME/build-tools/$ANDROID_BUILD_TOOLS/apksigner"
  "$aapt" dump badging "$work/$side.apk" > "$work/$side.badging"
  grep -Fq "name='com.example.divslayer.upgrade.qa' versionCode='$version'" "$work/$side.badging"
  grep -Eq "native-code:.*'x86_64'" "$work/$side.badging"
  "$apksigner" verify --print-certs "$work/$side.apk" | awk '/^Signer #[0-9]+ certificate SHA-256 digest:/ {print $NF}' > "$work/$side.signer"
  test "$(wc -l < "$work/$side.signer")" = 1
  grep -Eq '^[0-9a-f]{64}$' "$work/$side.signer"
done
cmp "$work/old.signer" "$work/new.signer"
XDG_DATA_HOME="$work/data-old" DIVSLAYER_UPGRADE_FIXTURE="$work/fixture" \
  timeout 90 godot --headless --fixed-fps 60 --path "$work/old" \
  --script "$project/.github/scripts/android-qa-upgrade-fixture.gd" > "$work/fixture.txt" 2>&1
grep -Fxq DIVSLAYER_ANDROID_UPGRADE_FIXTURE_PASS "$work/fixture.txt"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|ERROR: Failed to load script' "$work/fixture.txt"; then exit 1; fi
test -s "$work/fixture/save.json"
test -s "$work/fixture/settings.json"
printf 'DIVSLAYER_UPGRADE_DIR=%s\n' "$work" >> "$GITHUB_ENV"
