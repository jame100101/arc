#!/usr/bin/env bash
set -euo pipefail
die() { printf '%s\n' "$*" >&2; exit 1; }
# Never create a virtual display or silently switch to software.
[[ -n "${DISPLAY:-}" ]] || die "An existing hardware-accelerated X11 display is required."
[[ "${LIBGL_ALWAYS_SOFTWARE:-0}" == 0 ]] || die "Unset LIBGL_ALWAYS_SOFTWARE for this hardware-only runner."
: "${ARC_MOVIE_GPU_REGEX:?set a specific case-insensitive regex matching the expected GPU adapter}"
project="$(realpath "${1:?usage: run-m1-mechanical-movie.sh EXACT_CHECKOUT NEW_OUTPUT}")"
out="$(realpath -m "${2:?set a new output directory}")"
godot="$(realpath "${GODOT_BIN:?set the official Godot 4.6.3 binary}")"
sha="${ARC_MOVIE_SHA:?set exact expected source commit}"
[[ "$sha" =~ ^[a-f0-9]{40}$ ]]
test "$(git -C "$project" rev-parse HEAD)" = "$sha"
test -z "$(git -C "$project" status --porcelain --untracked-files=no)"
test ! -e "$out"
mkdir -p "$(dirname "$out")" "$out"
for cmd in ffmpeg ffprobe python3 timeout tar; do command -v "$cmd" >/dev/null; done
test "$("$godot" --version | tail -1)" = "4.6.3.stable.official.7d41c59c4"
test "$(df -Pk "$out" | awk 'END{print $4}')" -ge 4194304

temp="$(mktemp -d "$out/.work.XXXXXX")"
trap 'rm -rf -- "$temp"' EXIT
mkdir -p "$temp"/{home,import-data,probe-data,take-data,cache,config,project}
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
export XAUTHORITY="${XAUTHORITY:-$HOME/.Xauthority}"
export HOME="$temp/home" XDG_DATA_HOME="$temp/import-data" XDG_CACHE_HOME="$temp/cache" XDG_CONFIG_HOME="$temp/config"
export LC_ALL=C.UTF-8
printf '%s\n' "$sha" > "$out/source-sha.txt"
timeout 120 "$godot" --headless --path "$capture_project" --import > "$out/import.log" 2>&1
if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$out/import.log"; then exit 1; fi

render() {
  local data="$1" file="$2" log="$3" evidence="$4" deadline="$5" cap="$6"
  shift 6
  test -d "$data" && test -z "$(find "$data" -mindepth 1 -print -quit)" || die "Capture profile directory must be empty."
  # Keep the existing X11 authorization via XAUTHORITY if HOME is isolated.
  (ulimit -f 1572864
   XDG_DATA_HOME="$data" timeout --kill-after=5 "$deadline" "$godot" \
     --path "$capture_project" --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
     --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --disable-vsync --quit-after "$cap" \
     --write-movie "$file" --script res://tools/campaign/capture_m1_mechanical_route.gd \
     -- "--evidence=$evidence" "$@") > "$log" 2>&1 || die "Capture did not finish; see $log."
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$log"; then die "Capture error; see $log."; fi
  local adapter
  adapter="$(grep -m1 -E '^OpenGL API .* - Using Device:' "$log")" || die "Godot did not report an OpenGL adapter."
  if grep -Eiq 'llvmpipe|softpipe|swrast|software raster|swiftshader|lavapipe|Microsoft Basic Render' <<< "$adapter"; then
    die "Software adapter rejected: $adapter"
  fi
  grep -Eiq -- "$ARC_MOVIE_GPU_REGEX" <<< "$adapter" || die "Unexpected adapter: $adapter"
  printf '%s\n' "$adapter" > "$log.adapter"
}

validate() {
  local raw="$1" json="$2" label="$3" marks="$4"
  shift 4
  ffmpeg -nostdin -v error -xerror -threads 4 -i "$raw" -f null -
  ffmpeg -nostdin -v error -xerror -threads 4 -i "$raw" -map 0:v:0 -c:v libx264 -threads 4 -crf 20 \
    -preset fast -pix_fmt yuv420p -an -movflags +faststart "$temp/$label.mp4"
  python3 "$project/tools/campaign/verify_m1_movie.py" "$temp/$label.mp4" "$json" "$@" --json "$out/$label-decode.json"
  python3 - "$json" "$out/$label-decode.json" "$raw" "$marks" <<'CHECK'
import json, os, sys
route, decoded, avi, n = sys.argv[1:]
r, d = (json.load(open(p)) for p in (route, decoded))
assert r["rendered"] is True and not r["failures"] and len(r["events"]) == int(n)
assert abs(r["frames"] - d["frames"]) <= 3, (r["frames"], d["frames"])
assert d["audio"]["state"] == "absent"
# The short probe must leave headroom for the full 1200-frame raw capture.
if int(n) == 5:
    assert os.path.getsize(avi) * 1200 * 1.5 / d["frames"] < 1.25 * 1024**3
CHECK
}

common=(--max-mib 45 --need menu --need mechanical_selected --need forest --need standing --need rifle_aim)
# Probe the actual open forest, not only the cheap main menu. A timeout, wrong
# adapter, prematurely ended route or decode failure prevents the full run.
render "$temp/probe-data" "$temp/probe.avi" "$out/probe.log" "$out/probe-route.json" 95 600 --forest-probe
grep -Fxq 'ARC_MOVIE_RESULT|5 marks|0 failures' "$out/probe.log"
validate "$temp/probe.avi" "$out/probe-route.json" probe 5 "${common[@]}" --min-duration 5 --max-duration 20
rm -- "$temp/probe.avi" "$temp/probe.mp4"

render "$temp/take-data" "$temp/raw.avi" "$out/capture.log" "$out/route.json" 280 1205
cmp -s "$out/probe.log.adapter" "$out/capture.log.adapter" || die "Adapter changed between probe and full route."
grep -Fxq 'ARC_MOVIE_RESULT|10 marks|0 failures' "$out/capture.log"
validate "$temp/raw.avi" "$out/route.json" full 10 "${common[@]}" --min-duration 12 --max-duration 40 \
  --need open_ground_crouch --need picked_up --need inventory --need selected --need resumed
# The MP4 becomes a result only after validation. A semantic visual review is
# still required. This is synthetic keyboard/mouse, not native player input.
mv -- "$temp/full.mp4" "$out/arc-m1-mechanical-silent.mp4"
(cd "$out" && sha256sum arc-m1-mechanical-silent.mp4 route.json full-decode.json source-sha.txt capture.log.adapter > SHA256SUMS.txt)
