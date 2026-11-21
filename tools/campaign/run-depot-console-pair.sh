#!/usr/bin/env bash
# Opt-in and private: use real compact-campaign M3 seed before M4 starts.
set -euo pipefail
project="$(realpath "${1:?exact candidate checkout}")"
seed="$(realpath "${2:?earned M3 primary file from this compact CI job}")"
dest="$(realpath -m "${3:?new evidence directory}")"
engine="$(realpath "${GODOT_BIN:?official Godot 4.6.3}")"
script="$(cd "$(dirname "$0")" && pwd)/check_depot_console.gd"
base=f5f35a875fda312c3ee97b6a17ca530922149743
scene=scenes/maps/depot_yard.tscn
save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
test ! -e "$dest"; mkdir -p "$dest"
work=
old=
cleanup() {
  local status=$?
  if ((status)); then printf 'DEPOT_CONSOLE_PAIR=not_verified\n' >"$dest/status.log"; fi
  if [[ -n "$work" ]]; then
    git -C "$project" worktree remove --force "$old" >/dev/null 2>&1 || true
    rm -rf -- "$work"
  fi
}
trap cleanup EXIT
test "$(git -C "$project" rev-parse HEAD)" = "${GITHUB_SHA:?exact candidate expected}"
git -C "$project" merge-base --is-ancestor "$base" "$GITHUB_SHA"
test -z "$(git -C "$project" status --porcelain --untracked-files=no)"
[[ "$("$engine" --version | tail -1)" == 4.6.3.stable.official.7d41c59c4 ]]
command -v xvfb-run >/dev/null
work="$(mktemp -d "${RUNNER_TEMP:-/tmp}/arc-depot-console.XXXXXX")"
old="$work/base"
git -C "$project" worktree add --detach "$old" "$base" >"$dest/worktree.log" 2>&1
test "$(git -C "$old" rev-parse HEAD)" = "$base"
for tree in "$old" "$project"; do
  for f in "$scene" scripts/maps/depot_mission.gd tests/test_depot_input.gd project.godot \
    assets/ui/maps/pine_forest.png assets/characters/original_endoskeleton/original-endoskeleton.glb; do
    test -s "$tree/$f"; test "$(git -C "$tree" hash-object --no-filters "$f")" = "$(git -C "$tree" rev-parse "HEAD:$f")"
  done
done
printf '%s  %s\n' d105a43a7f0338c88897011e36d5e63c8dd44a0ff185560b8ef331bff8dc601e "$old/$scene" \
  d464a54f6d094218a4579379926f48c9aae96a96d930648ceb155b52119d27cb "$project/$scene" | sha256sum -c
cmp -s "$old/scripts/maps/depot_mission.gd" "$project/scripts/maps/depot_mission.gd"
{
  printf 'baseline=%s\ncandidate=%s\nrenderer=exact Godot 4.6.3 Xvfb Mesa software 1280x800\n' "$base" "$GITHUB_SHA"
  sha256sum "$seed" "$old/$scene" "$project/$scene" "$script"
} >"$dest/identity.log"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=5 LC_ALL=C.UTF-8
for label in before after; do
  target="$project"
  if [[ "$label" == before ]]; then target="$old"; fi
  run="$work/$label"
  out="$dest/$label"
  mkdir -p "$run"/{home,data,config,cache} "$out"
  install -D "$seed" "$run/data/$save"
  cmp -s "$seed" "$run/data/$save"
  export HOME="$run/home" XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
  if [[ "$label" == before ]]; then
    timeout 150 "$engine" --headless --path "$target" --import >"$dest/import.log" 2>&1
    if grep -Eq '^SCRIPT ERROR:|^ERROR:' "$dest/import.log"; then exit 1; fi
  fi
  timeout 100 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$engine" \
    --path "$target" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
    --script "$script" -- "--visual-dir=$out" "--evidence=$out/route.json" 2>&1 | tee "$out/route.log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$out/route.log"; then exit 1; fi
  grep -Eq '^DEPOT_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$out/route.log"
done
python3 - "$dest" <<'PY'
import hashlib, json, pathlib, struct, sys
dest = pathlib.Path(sys.argv[1])
details, projections, out = {}, {}, {}
for label in ("before","after"):
    root = dest/label; row = json.loads((root/"route.json").read_text())
    assert not row["failures"]
    details[label] = [r["detail"] for r in row["steps"] if r["step"].startswith("real lamp state confirms")]
    projections[label] = [r["detail"] for r in row["steps"] if r["step"] == "settled inspection camera projects actual lamp inside the native frame"]
    assert len(details[label]) == len(projections[label]) == 2
    assert all(r["error"] <= 1.5 for r in projections[label])
    a,b = details[label]
    assert a["camera"] == b["camera"] and a["camera_fov"] == b["camera_fov"]
    assert a["screen_pixel"] == b["screen_pixel"] and a["color"] != b["color"]
    assert not a["emission_enabled"] and not a["overridden"] and b["emission_enabled"] and b["overridden"]
    assert a["screen_pixel"] == projections[label][0]["screen_pixel"] == projections[label][1]["screen_pixel"]
    out[label] = {}
    for name in ("01-console-ready.png","02-console-sent.png"):
        data=(root/name).read_bytes()
        assert data[:8]==bytes.fromhex("89504e470d0a1a0a") and data[12:16]==b"IHDR"
        assert struct.unpack(">II",data[16:24])==(1280,800)
        out[label][name]=hashlib.sha256(data).hexdigest()
    assert len(set(out[label].values()))==2
assert projections["before"] == projections["after"], "matched lamp projections differed"
assert details["before"] == details["after"], "same camera, lamp and player trace did not match"
assert all(out["before"][name]!=out["after"][name] for name in out["before"]), "props changed but matching captures are identical"
(dest/"comparison.json").write_text(json.dumps(dict(files=out,lamp=details,projection=projections,manual_visual_review_required=True),indent=2)+"\n")
PY
printf 'DEPOT_CONSOLE_PAIR=captured_await_visual_review\n' >"$dest/status.log"
