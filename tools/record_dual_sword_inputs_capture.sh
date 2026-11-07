#!/usr/bin/env bash
# Silent actual-input review, 60 Hz runtime, normal-speed 720p30 delivery.
set -euo pipefail
PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
if ! cmp -s "$PROJECT/override.cfg" "$PROJECT/tools/capture_display_720.cfg"; then
 echo 'Capture only: use a disposable project copy and copy tools/capture_display_720.cfg to its absent override.cfg first. Do not replace an existing override or your working project.' >&2
 exit 2
fi
FREEZE=""; OUT=""; BUILD="TWO SWORDS | ONE IN EACH HAND"; WARNING=""
while (($#)); do
 case "$1" in
 --out) OUT="$2"; shift 2;;
 --freeze) FREEZE="$2"; shift 2;;
 --build) BUILD="$2"; shift 2;;
 --review-warning) WARNING="$2"; shift 2;;
 *) echo "Unknown option: $1" >&2; exit 2;;
 esac
done
[[ -n "$OUT" && ! -e "$OUT" ]] || { echo 'Provide a new --out directory'; exit 2; }
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
HOME_DIR=/tmp/godot-arm-clearance; mkdir -p "$HOME_DIR"
AUTH=$(mktemp /tmp/dual-sword-input-auth.XXXXXX)
DISPLAY_NUM=${ARM_CAPTURE_DISPLAY:-132}
[[ ! -e /tmp/.X${DISPLAY_NUM}-lock ]] || { echo "Display $DISPLAY_NUM already in use"; exit 2; }
xauth -f "$AUTH" add "127.0.0.1:$DISPLAY_NUM" . "$(mcookie)"
Xorg ":$DISPLAY_NUM" -config /etc/X11/xorg.conf -logfile "$OUT/xorg.log" -nolisten unix -nolisten local -listen tcp -auth "$AUTH" >"$OUT/xorg.stdout" 2>&1 &
XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"' EXIT
READY=0
for i in {1..100}; do
 if DISPLAY="127.0.0.1:$DISPLAY_NUM" XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1; then READY=1; break; fi
 sleep .1
done
[[ "$READY" == 1 ]] || { echo 'Xorg did not become ready'; exit 2; }
cd "$PROJECT"
if [[ -n "$FREEZE" ]]; then
 sha256sum -c "$FREEZE/frozen-runtime-sha256.txt" >"$OUT/frozen-runtime-precheck.log"
 sha256sum -c "$FREEZE/frozen-animation-sha256.txt" >"$OUT/frozen-animation-precheck.log"
fi
find scripts scenes -type f \( -name '*.gd' -o -name '*.tscn' \) -print0 | sort -z | xargs -0 sha256sum >"$OUT/runtime-source-sha256.txt"
sha256sum project.godot assets/animations/melee_cc0.res assets/animations/kaykit_melee_cc0.res >>"$OUT/runtime-source-sha256.txt"
sha256sum tools/record_dual_sword_inputs_capture.{gd,sh} tools/analyze_dual_sword_inputs.py tools/review_dual_sword_keyframes.py tools/dual_sword_input_observer_capture.gd >"$OUT/capture-tool-sha256.txt"
sha256sum override.cfg >"$OUT/display-override-sha256.txt"
printf '%s\n' "$BUILD" >"$OUT/build-label.txt"
set +e
DISPLAY="127.0.0.1:$DISPLAY_NUM" XAUTHORITY="$AUTH" HOME="$HOME_DIR" XDG_CONFIG_HOME="$HOME_DIR" XDG_DATA_HOME="$HOME_DIR" XDG_CACHE_HOME="$HOME_DIR" LIBGL_ALWAYS_SOFTWARE=1 UAL_EXTRAS=0 \
 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --write-movie "$OUT/raw.avi" -s res://tools/record_dual_sword_inputs_capture.gd -- "--out=$OUT" "--build=$BUILD" "--review-warning=$WARNING" "--geometry-out=$OUT/protected-final-poses.json" --compact >"$OUT/capture.log" 2>&1
STATUS=$?
set -e
if grep -Eq '^SCRIPT ERROR:|^ERROR:' "$OUT/capture.log"; then tail -60 "$OUT/capture.log"; exit 2; fi
printf '%s\n' "$STATUS" >"$OUT/engine-exit-status.txt"
[[ -e "$OUT/input-frames.json" ]] || { tail -60 "$OUT/capture.log"; exit "$STATUS"; }
ffmpeg -nostdin -i "$OUT/raw.avi" -vf fps=30 -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -an -movflags +faststart "$OUT/dual-sword-inputs-720p30.mp4" >"$OUT/encode.log" 2>&1
ffmpeg -nostdin -v error -i "$OUT/dual-sword-inputs-720p30.mp4" -f null - >"$OUT/full-decode.log" 2>&1
ffprobe -v error -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames -show_entries format=duration,size -of json "$OUT/dual-sword-inputs-720p30.mp4" >"$OUT/video-probe.json"
find scripts scenes -type f \( -name '*.gd' -o -name '*.tscn' \) -print0 | sort -z | xargs -0 sha256sum >"$OUT/runtime-source-sha256-after.txt"
sha256sum project.godot assets/animations/melee_cc0.res assets/animations/kaykit_melee_cc0.res >>"$OUT/runtime-source-sha256-after.txt"
diff -u "$OUT/runtime-source-sha256.txt" "$OUT/runtime-source-sha256-after.txt" >"$OUT/source-stability.diff"
set +e
python tools/analyze_dual_sword_inputs.py "$OUT" >"$OUT/summary.stdout.json"
ANALYSIS_STATUS=$?
set -e
if [[ -n "$FREEZE" ]]; then
 sha256sum -c "$FREEZE/frozen-runtime-sha256.txt" >"$OUT/frozen-runtime-postcheck.log"
 sha256sum -c "$FREEZE/frozen-animation-sha256.txt" >"$OUT/frozen-animation-postcheck.log"
fi
sha256sum -c "$OUT/display-override-sha256.txt" >"$OUT/display-override-postcheck.log"
echo "$OUT/dual-sword-inputs-720p30.mp4"
if [[ "$STATUS" != 0 ]]; then exit "$STATUS"; fi
exit "$ANALYSIS_STATUS"
