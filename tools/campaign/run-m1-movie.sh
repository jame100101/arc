#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "${1:?usage: run-m1-movie.sh EXACT_CHECKOUT NEW_OUTPUT}")"
out="$(realpath -m "${2:?set a new output directory}")"
godot="$(realpath "${GODOT_BIN:?set the official Godot 4.6.3 binary}")"
sha="${ARC_MOVIE_SHA:?set exact expected source commit}"
[[ "$sha" =~ ^[a-f0-9]{40}$ ]]
test "$(git -C "$project" rev-parse HEAD)" = "$sha"
test -z "$(git -C "$project" status --porcelain --untracked-files=no)"
test ! -e "$out"
mkdir -p "$(dirname "$out")" "$out"
for cmd in xvfb-run ffmpeg ffprobe python3 timeout tar; do command -v "$cmd" >/dev/null; done
test "$("$godot" --version | tail -1)" = "4.6.3.stable.official.7d41c59c4"
test "$(df -Pk "$out" | awk 'END{print $4}')" -ge 4194304

temp="$(mktemp -d "$out/.work.XXXXXX")"
trap 'rm -rf -- "$temp"' EXIT
mkdir -p "$temp"/{home,data,cache,config,project}
capture_project="$temp/project"
# Movie Maker reads project size settings before the capture script can resize
# the root window. --resolution alone did not change the recorded resolution.
# Reuse exact checked-out tracked bytes (including materialized LFS assets)
# in a private tree. The override is never written to the checkout.
git -C "$project" ls-files -z | tar -C "$project" --null -T - -cf - | tar -C "$capture_project" -xf -
test ! -e "$capture_project/override.cfg"
cat > "$capture_project/override.cfg" <<'CFG'
[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/size/window_width_override=1280
window/size/window_height_override=720
CFG
export HOME="$temp/home" XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache" XDG_CONFIG_HOME="$temp/config"
export LC_ALL=C.UTF-8 LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4
printf '%s\n' "$sha" > "$out/source-sha.txt"
timeout 120 "$godot" --headless --path "$capture_project" --import > "$out/import.log" 2>&1
if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$out/import.log"; then exit 1; fi

render() {
  # Cap each regular output file at 1.5 GiB, below the AVI container limit.
  (ulimit -f 1572864
   timeout 170 xvfb-run -a -s '-screen 0 1440x900x24 -nolisten tcp' "$godot" \
     --path "$capture_project" --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
     --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --disable-vsync "$@")
}
render --quit-after 60 --write-movie "$temp/probe.avi" res://scenes/front_menu.tscn > "$out/probe.log" 2>&1
if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$out/probe.log"; then exit 1; fi
ffmpeg -hide_banner -v error -xerror -threads 4 -i "$temp/probe.avi" -f null -
ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=width,height,r_frame_rate,nb_read_frames \
  -of json "$temp/probe.avi" > "$out/probe.json"
python3 - "$out/probe.json" "$temp/probe.avi" <<'PY' 2>&1 | tee "$out/probe-gate.log"
import json, os, sys
from fractions import Fraction
s = json.load(open(sys.argv[1]))['streams'][0]
if (s['width'], s['height']) != (1280,720):
    raise SystemExit(f"Movie Maker raster mismatch: encoded {s['width']}x{s['height']}; required 1280x720")
if Fraction(s['r_frame_rate']) != 30 or not 58 <= int(s['nb_read_frames']) <= 61:
    raise SystemExit(f"Movie Maker timing mismatch: {s['r_frame_rate']} fps, {s['nb_read_frames']} decoded frames; required 30 fps and approx. 60 frames")
if os.path.getsize(sys.argv[2]) * (720 / int(s['nb_read_frames'])) * 1.5 >= 1024**3:
    raise SystemExit("Movie Maker projected AVI size exceeds the 1 GiB preflight budget")
print("Movie Maker probe passed: 1280x720 at 30 fps; full decode and disk budget verified")
PY
rm -- "$temp/probe.avi"

render --quit-after 720 --write-movie "$temp/raw.avi" --script res://tools/campaign/capture_m1_movie.gd \
  -- "--evidence=$out/route.json" > "$out/capture.log" 2>&1
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$out/capture.log"; then exit 1; fi
grep -Fxq 'ARC_MOVIE_RESULT|6 marks|0 failures' "$out/capture.log"
test -s "$out/route.json"
ffprobe -v error -count_frames -show_format -show_streams -of json "$temp/raw.avi" > "$out/raw-probe.json"
ffmpeg -hide_banner -v error -xerror -threads 4 -i "$temp/raw.avi" -f null -
# Publish a clearly silent visual excerpt; the raw mixer is measured separately.
if grep -Eq '"codec_type": "audio"' "$out/raw-probe.json"; then
  ffmpeg -hide_banner -nostats -i "$temp/raw.avi" -map 0:a:0 -af astats -f null - > "$out/raw-audio.log" 2>&1
else
  printf '%s\n' 'No audio stream in the raw capture.' > "$out/raw-audio.log"
fi
ffmpeg -hide_banner -v error -xerror -threads 4 -i "$temp/raw.avi" -map 0:v:0 -c:v libx264 -threads 4 -crf 20 \
  -preset fast -pix_fmt yuv420p -an -movflags +faststart "$out/arc-m1-silent.mp4"
ffmpeg -hide_banner -v error -xerror -threads 4 -i "$out/arc-m1-silent.mp4" -f null -
python3 "$project/tools/campaign/verify_m1_movie.py" "$out/arc-m1-silent.mp4" "$out/route.json" \
  --min-duration 12 --max-duration 23 --max-mib 45 \
  --need menu --need forest --need picked_up --need inventory --need selected --need resumed \
  --json "$out/verify.json"
