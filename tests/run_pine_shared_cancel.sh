#!/usr/bin/env bash
# Safe to run alongside other suites: fresh profile per cancellation variant.
set -euo pipefail
project="$(realpath "${1:?project path required}")"
out="$(realpath -m "${2:?evidence directory required}")"
runner="$(realpath "$(dirname "$0")")"
godot="${GODOT_BIN:-godot}"
test_script="$runner/test_pine_shared_cancel_input.gd"
mkdir -p "$out"
export UAL_EXTRAS=0
for variant in inflight warm-cache; do
  dir="$(mktemp -d "$out/$variant.XXXXXX")"
  export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
  mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  timeout 110 "$godot" --headless --path "$project" --fixed-fps 60 --script res://tests/test_normal_sortie.gd -- --mode=success "--evidence=$dir/mission1.json" 2>&1 | tee "$dir/mission1.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/mission1.log"
  grep -Eq '^SORTIE_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/mission1.log"
  test -s "$dir/mission1.json"
  timeout 110 "$godot" --headless --path "$project" --fixed-fps 60 --script "$test_script" -- "--mode=$variant" "--evidence=$dir/cancel.json" 2>&1 | tee "$dir/cancel.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/cancel.log"
  grep -Eq "^ARC_SHARED_CANCEL_RESULT\\|$variant\\|[1-9][0-9]* steps\\|0 failures$" "$dir/cancel.log"
  test -s "$dir/cancel.json"
done
printf '%s\n' 'ARC_SHARED_CANCEL_SUITE|inflight+warm-cache|PASS'
