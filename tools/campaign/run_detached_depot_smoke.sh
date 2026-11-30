#!/usr/bin/env bash
# Test trusted ARC resources with Godot, not a platform release executable.
set -euo pipefail
if [[ $# != 5 ]]; then
  echo "Usage: bash $0 GODOT_4_6_3_LINUX ARC.pck PCK_SHA256 EARNED_THREE_CLEAR_DIR_OR_DASH NEW_OUTPUT_DIR" >&2
  exit 2
fi
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
engine="$(realpath -e -- "$1")"
pack="$(realpath -e -- "$2")"
seed_arg="$4"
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
route="${ARC_DETACHED_ROUTE:-depot}"
case "$route" in
  depot) entry=tests/test_depot_input.gd; start=depot; reader="$entry"; reread=read; fps=60;;
  late)
    [[ "${ARC_DEPOT_SCREEN:-headless}" == headless ]] || { echo 'Late route supports headless here; use the dedicated movie runner for video' >&2; exit 2; }
    entry=tools/campaign/qa_late_campaign_movie.gd; start=late
    reader=tests/test_campaign_main_six.gd; reread=main-six-read; fps=30;;
  six)
    [[ "${ARC_DEPOT_SCREEN:-headless}" == headless ]] || { echo 'Six-sortie route supports headless here; this is not the continuous video runner' >&2; exit 2; }
    entry=tests/test_campaign_main_six.gd; start=main-six
    reader="$entry"; reread=main-six-read; fps=60;;
  *) echo 'ARC_DETACHED_ROUTE must be depot, late or six' >&2; exit 2;;
esac
if [[ "$route" == six ]]; then
  [[ "$seed_arg" == - ]] || { echo 'Six-sortie smoke requires an empty profile (pass - as argument 4)' >&2; exit 2; }
else
  seed="$(realpath -e -- "$seed_arg")"
fi
mkdir -- "$5"
out="$(cd -- "$5" && pwd -P)"
mkdir -- "$out"/{harness,run-cwd,home,data,config,cache,before,settled,reopened}
export HOME="$out/home" XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config" XDG_CACHE_HOME="$out/cache"
profile="$out/data/godot/app_userdata/FIELD 07 - Whitebox Recovery"
mkdir -p -- "$profile"

# Stage only reachable test sources; retain production res:// lookups in the PCK.
python3 - "$repo" "$out/harness" "$entry" "$reader" <<'PY'
from pathlib import Path
import hashlib
import json
import re
import sys
checkout, harness = (Path(p) for p in sys.argv[1:3])
todo, seen, identities = list(sys.argv[3:]), set(), {}
pattern = re.compile(r'"res://((?:tests|tools)/[a-zA-Z0-9_/]+[.]gd)"')
while todo:
    rel = todo.pop()
    if rel in seen:
        continue
    seen.add(rel)
    raw = (checkout / rel).read_bytes()
    identities[rel] = hashlib.sha256(raw).hexdigest()
    text = raw.decode("utf-8")
    def resolve(match):
        dependency = match[1]
        todo.append(dependency)
        return json.dumps((harness / dependency).as_posix(), ensure_ascii=False)
    path = harness / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(pattern.sub(resolve, text), encoding="utf-8")
(harness / "sources.json").write_text(json.dumps(identities, sort_keys=True) + "\n", encoding="utf-8")
PY

copy_profile() {
  for name in arc_campaign_v1.json arc_campaign_v1.json.bak; do
    cp -- "$1/$name" "$2/$name"
  done
}
if [[ "$route" != six ]]; then
  copy_profile "$seed" "$out/before"
  copy_profile "$out/before" "$profile"
fi
printf 'PCK SHA-256: %s\nEngine SHA-256: %s\nMode: %s\nRoute: %s\n' "$pck_hash" "$engine_hash" "${ARC_DEPOT_SCREEN:-headless}" "$route" >"$out/runtime.txt"
run() {
  local script="$1" mode="$2"; shift 2
  (cd -- "$out/run-cwd"; timeout 240 "$engine" "${args[@]}" --main-pack "$pack" --fixed-fps "$fps" --audio-driver Dummy \
    --script "$out/harness/$script" -- --mode="$mode" --evidence="$out/$mode.json" "$@") >"$out/$mode.log" 2>&1
}
visual=()
if [[ "${ARC_DEPOT_SCREEN:-headless}" == x11 ]]; then visual=(--visual-dir="$out/frames"); fi
run "$entry" "$start" "${visual[@]}"
copy_profile "$profile" "$out/settled"
run "$reader" "$reread"
copy_profile "$profile" "$out/reopened"
if [[ "$route" == depot ]]; then
  for step in depot read; do
    test -s "$out/$step.json"
    grep -E '^DEPOT_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$out/$step.log"
  done
  python3 "$repo/tools/campaign/verify_depot_first_clear.py" "$out/before" "$out/settled" "$out/reopened" >"$out/first-clear.json"
else
  if [[ "$route" == late ]]; then
    grep -E '^LATE_MOVIE_RESULT\|13\|[1-9][0-9]*\|0\|[1-9][0-9]*$' "$out/late.log"
  else
    for step in main-six main-six-read; do
      test -s "$out/$step.json"
      grep -E '^PINE_RELAY_RESULT\|[1-9][0-9]* steps\|0 failures$' "$out/$step.log"
    done
  fi
  test -s "$out/main-six-read.json"
  for name in arc_campaign_v1.json arc_campaign_v1.json.bak; do
    cmp -- "$out/settled/$name" "$out/reopened/$name"
  done
fi
test "$(sha256sum -- "$pack" | cut -d' ' -f1)" = "$pck_hash"
