#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "${1:?exact candidate project}")"
seed="$(realpath "${2:?genuinely earned same-SHA post-M6 primary file}")"
out="$(realpath -m "${3:?fresh evidence dir}")"
engine="$(realpath "${GODOT_BIN:?verified Godot 4.6.3}")"
src="$(cd "$(dirname "$0")" && pwd)"
test ! -e "$out"; mkdir -p "$out"
work="$(mktemp -d "${RUNNER_TEMP:-/tmp}/arc-ridge-postready.XXXXXX")"
cleanup() {
  local rc=$?
  if ((rc)); then rm -f -- "$out/excerpt.mp4"; echo not_verified >"$out/status.log"; fi
  rm -rf -- "$work"
}
trap cleanup EXIT
[[ "${ARC_CAPTURE_SHA:?}" =~ ^[0-9a-f]{40}$ ]]
[[ "$(git -C "$project" rev-parse HEAD)" == "$ARC_CAPTURE_SHA" && "${ARC_SEED_SHA:?SHA from witnessed same-job route}" == "$ARC_CAPTURE_SHA" ]]
[[ -z "$(git -C "$project" status --porcelain --untracked-files=no)" ]]
[[ "$("$engine" --version | tail -1)" == 4.6.3.stable.official.7d41c59c4 ]]
command -v xvfb-run >/dev/null
for f in assets/ui/maps/pine_forest.png assets/maps/pine_forest/rocky_trail.jpg assets/characters/original_endoskeleton/original-endoskeleton.glb; do
  test "$(git -C "$project" hash-object --no-filters "$f")" = "$(git -C "$project" rev-parse "HEAD:$f")"
done
# Actual game scripts/resources stay byte-identical; four requested viewport sizes only in this staging copy.
stage="$work/game"
mkdir -p "$stage" "$work"/{home,data,cache,config}
tar -C "$project" --exclude=.git --exclude=.godot -cf - . | tar -C "$stage" -xf -
python3 - "$stage/project.godot" <<'PY'
import pathlib,re,sys
p=pathlib.Path(sys.argv[1]); s=p.read_text()
for w in ('viewport','window'):
    for axis,value in [('width',640),('height',360)]:
        key=f"window/size/{w}_{axis}"+("_override" if w=="window" else "")
        s,n=re.subn(r"(?m)^"+key+r"=[0-9]+$",f"{key}={value}",s)
        assert n==1,key
p.write_text(s)
PY
save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
install -D "$seed" "$work/data/$save"
cmp -s "$seed" "$work/data/$save"
export HOME="$work/home" XDG_DATA_HOME="$work/data" XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4 LC_ALL=C.UTF-8
{ echo "source=$ARC_CAPTURE_SHA same_job_seed_source=$ARC_SEED_SHA engine=$("$engine" --version | tail -1)"
  sha256sum "$seed" "$project/project.godot" "$stage/project.godot" "$src/capture_ridge_postready.gd" "$src/verify_ridge_postready.py"
} >"$out/identity.log"
timeout 150 "$engine" --headless --path "$stage" --import >"$out/import.log" 2>&1
if grep -Eq '^SCRIPT ERROR:|^ERROR:' "$out/import.log"; then exit 1; fi
# Dedicated capture process group only; no user processes affected.
start=$SECONDS
timeout -k 1 112 xvfb-run -a -s '-screen 0 640x360x24 -nolisten tcp' "$engine" \
  --path "$stage" --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 640x360 --fixed-fps 20 --disable-vsync --script "$src/capture_ridge_postready.gd" \
  -- "--output-dir=$work" "--evidence=$work/route.json" >"$out/capture.log" 2>&1 &
pid=$!
while kill -0 "$pid" 2>/dev/null; do
  if [[ $(grep -Ec '^(RIDGE_EXCERPT|RIDGE_POSTREADY_LAUNCH)\|' "$out/capture.log" || :) -gt 0 ]]; then
    age=$(( $(date +%s) - $(stat -c %Y "$out/capture.log") ))
    if ((age>=8)); then echo '8-second capture progress stall' >"$out/watchdog.log"; kill -TERM "$pid" 2>/dev/null || :; break; fi
  elif ((SECONDS-start>=17)); then
    echo 'unrecorded menu setup timed out' >"$out/watchdog.log"; kill -TERM "$pid" 2>/dev/null || :; break
  fi
  sleep .2
done
rc=0; wait "$pid" || rc=$?
printf 'renderer_exit=%s\n' "$rc" > "$out/renderer-exit.log"
for f in trace.jsonl route.json launch.json; do if [[ -f "$work/$f" ]]; then cp -- "$work/$f" "$out/"; fi; done
if ((rc != 0)) || [[ -e "$out/watchdog.log" ]]; then exit 1; fi
if grep -Eq '^SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$out/capture.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$out/capture.log"
remaining() {
  local left=$((120-(SECONDS-start)))
  if ((left<1)); then echo '120-second capture/encode/verify watchdog' >&2; return 1; fi
  printf '%s
' "$left"
}
left="$(remaining)"
timeout "$left" ffmpeg -v error -xerror -f rawvideo -pixel_format rgb24 -video_size 640x360 -framerate 20 \
  -i "$work/frames.rgb" -an -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p -fps_mode passthrough \
  -movflags +faststart "$work/excerpt.mp4" >"$out/encode.log" 2>&1
left="$(remaining)"
timeout "$left" python3 "$src/verify_ridge_postready.py" "$work" "$work/excerpt.mp4" "$out/verify.json" >"$out/verify.log" 2>&1
mv -- "$work/excerpt.mp4" "$out/excerpt.mp4"
echo captured_await_manual_visual_review >"$out/status.log"
