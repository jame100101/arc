#!/usr/bin/env bash
# Test trusted ARC resources with Godot, not a platform release executable.
set -euo pipefail
if [[ $# != 5 ]]; then
  echo "Usage: bash $0 GODOT_4_6_3_LINUX ARC.pck PCK_SHA256 EARNED_THREE_CLEAR_DIR NEW_OUTPUT_DIR" >&2
  exit 2
fi
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
engine="$(realpath -e -- "$1")"
pack="$(realpath -e -- "$2")"
seed="$(realpath -e -- "$4")"
pck_hash="$3"
[[ "$pck_hash" =~ ^[0-9a-f]{64}$ ]] || { echo 'Expected a lowercase PCK SHA-256' >&2; exit 2; }
actual_hash="$(sha256sum -- "$pack" | cut -d' ' -f1)"
[[ "$actual_hash" == "$pck_hash" ]] || { echo 'Detached PCK does not match the pinned hash' >&2; exit 1; }
engine_hash="$(sha256sum -- "$engine" | cut -d' ' -f1)"
[[ "$engine_hash" == f64d4ed19fc9df9440321653fcc80df8c6e365ba7b6de0a29e2cfa9fa71bfeb3 ]] || { echo 'Use pinned official Linux Godot 4.6.3' >&2; exit 1; }
case "${ARC_DEPOT_SCREEN:-headless}" in
  headless) args=(--headless);;
  x11)
    export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4
    args=(--display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 --disable-vsync);;
  *) echo 'ARC_DEPOT_SCREEN must be headless or x11' >&2; exit 2;;
esac
mkdir -- "$5"
out="$(cd -- "$5" && pwd -P)"
mkdir -- "$out"/{harness,run-cwd,home,data,config,cache,before,settled,reopened}
export HOME="$out/home" XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache"
profile="$out/data/godot/app_userdata/FIELD 07 - Whitebox Recovery"
mkdir -p -- "$profile"

# Read only the original three test sources; expose no production source tree to the runtime.
python3 - "$repo/tests" "$out/harness" <<'PY'
from pathlib import Path
import json
import sys
tests, harness = (Path(p) for p in sys.argv[1:])
for dep in ('test_normal_sortie', 'depot_input_route'):
    (harness / (dep + '.gd')).write_bytes((tests / (dep + '.gd')).read_bytes())
s = (tests / 'test_depot_input.gd').read_text(encoding='utf-8')
for dep in ('test_normal_sortie', 'depot_input_route'):
    name = dep + '.gd'
    original = '"res://tests/' + name + '"'
    if s.count(original) != 1:
        raise SystemExit('Depot fixture dependencies changed; inspect before running')
    s = s.replace(original, json.dumps((harness / name).as_posix(), ensure_ascii=False))
(harness / 'test_depot_input.gd').write_text(s, encoding='utf-8')
PY

copy_profile() {
  for name in arc_campaign_v1.json arc_campaign_v1.json.bak; do
    cp -- "$1/$name" "$2/$name"
  done
}
copy_profile "$seed" "$out/before"
copy_profile "$out/before" "$profile"
printf 'PCK SHA-256: %s\nEngine SHA-256: %s\nMode: %s\n' "$pck_hash" "$engine_hash" "${ARC_DEPOT_SCREEN:-headless}" >"$out/runtime.txt"
run() {
  local mode="$1"; shift
  (cd -- "$out/run-cwd"; timeout 240 "$engine" "${args[@]}" --main-pack "$pack" --fixed-fps 60 --audio-driver Dummy \
    --script "$out/harness/test_depot_input.gd" -- --mode="$mode" --evidence="$out/$mode.json" "$@") >"$out/$mode.log" 2>&1
  test -s "$out/$mode.json"
  grep -Eq '^DEPOT_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$out/$mode.log"
}
visual=()
if [[ "${ARC_DEPOT_SCREEN:-headless}" == x11 ]]; then visual=(--visual-dir="$out/frames"); fi
run depot "${visual[@]}"
copy_profile "$profile" "$out/settled"
run read
copy_profile "$profile" "$out/reopened"
python3 "$repo/tools/campaign/verify_depot_first_clear.py" "$out/before" "$out/settled" "$out/reopened" >"$out/first-clear.json"
test "$(sha256sum -- "$pack" | cut -d' ' -f1)" = "$pck_hash"
grep '^DEPOT_INPUT_RESULT' "$out/depot.log" "$out/read.log"
