#!/usr/bin/env bash
# Exact paired evidence. Run only on the private 1280x800 job after genuine M6.
set -euo pipefail
project="$(realpath "${1:?exact candidate checkout}")"
seed="$(realpath "${2:?genuine post-M6 primary save file}")"
dest="$(realpath -m "${3:?fresh artifact output directory}")"
godot_bin="$(realpath "${GODOT_BIN:?official Godot 4.6.3 binary path}")"
script="$(cd "$(dirname "$0")" && pwd)/test_ridge_art.gd"
base=6a7de89c043e6657c0b31309bb4c4420703be076
candidate="${GITHUB_SHA:?expected candidate SHA}"
scene=scenes/maps/ridge_outpost.tscn
save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
mkdir -p "$dest"
work=
old=
cleanup() {
  local status=$?
  if ((status != 0)); then echo 'RIDGE_ART_PAIR=not_verified' >"$dest/step-result.log"; fi
  if [[ -n "$work" ]]; then
    git -C "$project" worktree remove --force "$old" >/dev/null 2>&1 || true
    rm -rf -- "$work"
  fi
}
trap cleanup EXIT
[[ "$(git -C "$project" rev-parse HEAD)" == "$candidate" && "$candidate" != "$base" ]]
git -C "$project" merge-base --is-ancestor "$base" "$candidate"
[[ -z "$(git -C "$project" status --porcelain --untracked-files=no)" ]]
[[ "$("$godot_bin" --version | tail -1)" == 4.6.3.stable.official.7d41c59c4 ]]
command -v xvfb-run >/dev/null
work="$(mktemp -d "${RUNNER_TEMP:-/tmp}/arc-ridge-art.XXXXXX")"
old="$work/baseline"
git -C "$project" worktree add --detach "$old" "$base" >"$dest/baseline-worktree.log" 2>&1
[[ "$(git -C "$old" rev-parse HEAD)" == "$base" ]]
verify_file() {
  local p="$1" f="$2"
  [[ -s "$p/$f" && "$(git -C "$p" hash-object --no-filters "$f")" == "$(git -C "$p" rev-parse "HEAD:$f")" ]]
  if head -c42 "$p/$f" | grep -aqF "version https://git-lfs.github.com/spec/v1"; then return 1; fi
}
for tree in "$old" "$project"; do
  for f in "$scene" project.godot scripts/maps/ridge_mission.gd tests/test_ridge_signal_input.gd \
    assets/maps/pine_forest/rocky_trail.jpg assets/characters/original_endoskeleton/original-endoskeleton.glb; do
    verify_file "$tree" "$f"
  done
done
verify_file "$project" "${script#"$project/"}"
printf '%s  %s\n' 8df06c0d8b931c61865bb5934638cfef82547aad4a9eeae6fe3a8dce1f1dfb46 "$old/$scene" | sha256sum -c
if cmp -s "$old/$scene" "$project/$scene"; then echo "Ridge art scene unchanged" >&2; exit 1; fi
{
  printf 'baseline=%s\ncandidate=%s\n' "$base" "$candidate"
  printf 'engine=%s\n' "$("$godot_bin" --version | tail -1)"
  printf 'native 1280x800 | Xvfb/Mesa software | identical temporary inspection cameras\n'
  printf 'seed sha256: '; sha256sum "$seed"
  sha256sum "$old/$scene" "$project/$scene" "$script"
} > "$dest/ridge-art-identity.log"
export LC_ALL=C.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS="${LP_NUM_THREADS:-5}"
for label in before after; do
  target="$project"
  [[ "$label" != before ]] || target="$old"
  localdir="$work/$label"
  mkdir -p "$localdir"/{home,data,config,cache} "$dest/$label"
  install -D "$seed" "$localdir/data/$save"
  cmp -s "$seed" "$localdir/data/$save"
  export HOME="$localdir/home" XDG_DATA_HOME="$localdir/data" XDG_CONFIG_HOME="$localdir/config" XDG_CACHE_HOME="$localdir/cache"
  # Existing 1280x800 workflow imported candidate. Only exact detached predecessor needs import.
  if [[ "$label" == before ]]; then
    timeout 150 "$godot_bin" --headless --path "$target" --import >"$dest/baseline-import.log" 2>&1
    if grep -Eq '^SCRIPT ERROR:|^ERROR:' "$dest/baseline-import.log"; then exit 1; fi
  fi
  out="$dest/$label"
  timeout 75 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
    --path "$target" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
    --script "$script" -- --mode=art-visual "--visual-dir=$out" "--evidence=$out/route.json" "--probe-json=$out/world.json" \
    2>&1 | tee "$out/capture.log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$out/capture.log"; then exit 1; fi
  grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$out/capture.log"
done
python3 - "$dest" <<'PY'
import hashlib, json, pathlib, struct, sys
root = pathlib.Path(sys.argv[1])
b, a = [json.loads((root / label / "world.json").read_text()) for label in ("before", "after")]
assert b["stable"] == a["stable"], "collision/minimap/live interaction signatures differ"
assert set(a["geometry"]) > set(b["geometry"]), "candidate live prop detail was not loaded"
pairs = {}
for prop in ("relay", "shed"):
    name = f"00-ridge-{prop}-prop.png"
    hashes = []
    for label in ("before", "after"):
        png = (root / label / name).read_bytes()
        assert png.startswith(bytes.fromhex("89504e470d0a1a0a")) and png[12:16] == b"IHDR"
        assert struct.unpack(">II", png[16:24]) == (1280, 800)
        hashes.append(hashlib.sha256(png).hexdigest())
    assert hashes[0] != hashes[1], f"{prop} native matched PNGs are identical"
    pairs[prop] = dict(before_sha256=hashes[0], after_sha256=hashes[1])
(root / "comparison.json").write_text(json.dumps(dict(exact_native_pairs=pairs, stable_equal=True,
    static_collision_records=len(b["stable"]["colliders"]), visual_review_required=True), indent=2) + "\n")
PY
echo 'RIDGE_ART_PAIR=captured_await_human_visual_review' | tee "$dest/step-result.log"
