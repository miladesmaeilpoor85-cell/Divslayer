#!/usr/bin/env bash
# Exercise the real Android QA focus gate against representative dumpsys output.
set -euo pipefail

target="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/android-qa-touch-emulator.sh"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cd "$work"

game='  mCurrentFocus=Window{fabc123 u0 com.example.divslayer.qa/com.godot.game.GodotApp}'
launcher='  mCurrentFocus=Window{fabc123 u0 Application Not Responding: com.google.android.apps.nexuslauncher}'
game_anr='  mCurrentFocus=Window{fabc123 u0 Application Not Responding: com.example.divslayer.qa}'
other_dialog='  mCurrentFocus=Window{fabc123 u0 App Error: com.google.android.apps.nexuslauncher}'
other_app='  mCurrentFocus=Window{fabc123 u0 com.google.android.apps.nexuslauncher/.NexusLauncherActivity}'
spoof='  mCurrentFocus=Window{fabc123 u0 Not Application Not Responding: com.google.android.apps.nexuslauncher}'
stale='  mFocusedApp=ActivityRecord{111 u0 com.example.divslayer.qa/.MainActivity t1}'

run_case() (
  local name="$1" fixture="$2" permission="$3" should_pass="$4" stops="$5" starts="$6"
  local command_log="$work/$name.cmd" out="$work/$name.out" rc=0
  : > "$command_log"
  export GITHUB_ACTIONS=true
  if [[ "$fixture" == not_ci ]]; then unset GITHUB_ACTIONS; fi
  sleep() { :; }
  timeout() {
    shift
    case "$*" in
      'adb get-serialno')
        case "$fixture" in
          physical) echo 'XYZ123456' ;;
          ambiguous_device) echo 'unknown'; return 1 ;;
          not_ci) return 99 ;;
          *) echo 'emulator-5554' ;;
        esac ;;
      'adb shell dumpsys window')
        case "$fixture" in
          game|no_resume|failed_resume) echo "$game" ;;
          recover)
            if grep -Fq 'am start' "$command_log"; then echo "$game"; else echo "$launcher"; fi ;;
          launcher|failed_stop|physical|ambiguous_device|not_ci) echo "$launcher" ;;
          game_anr) echo "$game_anr" ;;
          other_dialog) echo "$other_dialog" ;;
          other_app) echo "$other_app" ;;
          spoof) echo "$spoof" ;;
          false_game_window) echo '  mCurrentFocus=Window{fabc123 u0 Debug Overlay com.example.divslayer.qa/.MainActivity}' ;;
          stale) echo "$stale" ;;
          ambiguous) printf '%s\n' "$launcher" "$game" ;;
          failed_dump) echo "$launcher"; return 124 ;;
          *) return 99 ;;
        esac ;;
      'adb shell dumpsys activity activities')
        if [[ "$fixture" == no_resume ]]; then
          echo 'topResumedActivity=ActivityRecord{aa u0 other.app/.Activity t1}'
        else
          echo 'topResumedActivity=ActivityRecord{aa u0 com.example.divslayer.qa/.MainActivity t1}'
        fi
        if [[ "$fixture" == failed_resume ]]; then return 124; fi ;;
      'adb shell am force-stop com.google.android.apps.nexuslauncher')
        [[ "${ANDROID_SERIAL:-}" == emulator-5554 ]] || return 99
        echo "$*" >> "$command_log"
        if [[ "$fixture" == failed_stop ]]; then return 1; fi ;;
      'adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.example.divslayer.qa')
        [[ "${ANDROID_SERIAL:-}" == emulator-5554 ]] || return 99
        echo "$*" >> "$command_log" ;;
      *) echo "Unexpected command: $*" >&2; return 99 ;;
    esac
  }
  # The entry-point script only installs/launches when executed directly.
  source "$target" >/dev/null
  trap - EXIT
  assert_game_window "$permission" > "$out" 2>&1 || rc=$?
  if [[ "$should_pass" == yes ]]; then
    [[ "$rc" == 0 ]] || { cat "$out"; return 1; }
  else
    [[ "$rc" != 0 ]] && grep -Fq 'input will not be sent' "$out" || { cat "$out"; return 1; }
  fi
  [[ "$(grep -Fc 'am force-stop' "$command_log" || true)" == "$stops" ]]
  [[ "$(grep -Fc 'am start' "$command_log" || true)" == "$starts" ]]
  echo "PASS: $name"
)

run_case healthy game yes yes 0 0
run_case one_recovery recover yes yes 1 1
run_case persistent_launcher launcher yes no 1 1
run_case late_launcher launcher no no 0 0
run_case failed_force_stop failed_stop yes no 1 0
run_case game_anr game_anr yes no 0 0
run_case ordinary_dialog other_dialog yes no 0 0
run_case other_app other_app yes no 0 0
run_case spoofed_window spoof yes no 0 0
run_case stale_focused_app stale yes no 0 0
run_case ambiguous_focus ambiguous yes no 0 0
run_case partial_window_dump failed_dump yes no 0 0
run_case no_game_resume no_resume yes no 0 0
run_case partial_resume failed_resume yes no 0 0
run_case physical_phone physical yes no 0 0
run_case ambiguous_adb_device ambiguous_device yes no 0 0
run_case outside_ci not_ci yes no 0 0
run_case false_game_window false_game_window yes no 0 0
