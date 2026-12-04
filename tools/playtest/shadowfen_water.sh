#!/usr/bin/env bash
# Usage: bash tools/playtest/shadowfen_water.sh A|B pier|stone [existing run directory]
set -eu
project=$(cd "$(dirname "$0")/../.." && pwd)
variant=${1:-B}
route=${2:-pier}
if [[ "$variant" != A && "$variant" != B ]] || [[ "$route" != pier && "$route" != stone ]]; then
  printf 'Usage: %s A|B pier|stone [existing run directory]\n' "$0" >&2
  exit 2
fi
resume=()
if [[ $# -ge 3 ]]; then
  run=$(cd "$3" && pwd)
  resume=(--resume-water)
else
  run=$(mktemp -d "${TMPDIR:-/tmp}/divslayer-shadowfen-XXXXXXXX")
fi
printf 'Shadowfen trial profile and log: %s\n' "$run"
export XDG_DATA_HOME="$run/profile"
exec godot --path "$project" --resolution "${SHADOWFEN_RESOLUTION:-854x400}" -- \
  --test res://tests/shadowfen_water_playtest.gd --playtest --variant "$variant" --dry-route "$route" \
  --lang "${SHADOWFEN_LANG:-fa}" "${resume[@]}"
