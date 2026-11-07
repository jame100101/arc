#!/usr/bin/env bash
# Run only after candidate frozen. Disposable display-only copy, 60Hz source / 30fps delivery.
set -euo pipefail
SRC="$(realpath "$1")"; OUT="$(realpath -m "$2")"
[[ ! -e "$OUT" ]] || { echo 'Output must be new'; exit 2; }
mkdir -p "$OUT"
cp -a "$SRC" "$OUT/capture_project"
P="$OUT/capture_project"
[[ ! -e "$P/override.cfg" ]] || { echo 'Unexpected existing display override'; exit 2; }
cp "$P/tools/capture_display_720.cfg" "$P/override.cfg"
(cd "$P"; find scripts scenes assets -type f ! -name '*.import' -print0 | sort -z | xargs -0 sha256sum; sha256sum project.godot) > "$OUT/runtime-before.sha256"
sha256sum "$P/tools/record_retained_actions.gd" "$0" > "$OUT/capture-tools.sha256"
sha256sum "$P/override.cfg" > "$OUT/display-fixture.sha256"
D=${RETAINED_DISPLAY:-401}; [[ ! -e /tmp/.X${D}-lock ]] || { echo 'Display occupied'; exit 2; }
AUTH=$(mktemp /tmp/retained-auth.XXXXXX); H=$(mktemp -d /tmp/retained-home.XXXXXX)
xauth -f "$AUTH" add "127.0.0.1:$D" . "$(mcookie)"
Xorg ":$D" -config /etc/X11/xorg.conf -logfile "$OUT/xorg.log" -nolisten unix -nolisten local -listen tcp -auth "$AUTH" > "$OUT/xorg.stdout" 2>&1 & XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"' EXIT
READY=0
for i in {1..100}; do if DISPLAY="127.0.0.1:$D" XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1; then READY=1; break; fi; sleep .1; done
[[ "$READY" == 1 ]] || exit 2
DISPLAY="127.0.0.1:$D" XAUTHORITY="$AUTH" HOME="$H" XDG_CONFIG_HOME="$H" XDG_DATA_HOME="$H" XDG_CACHE_HOME="$H" LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 UAL_EXTRAS=0 \
 godot --path "$P" --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --write-movie "$OUT/raw.avi" -s res://tools/record_retained_actions.gd -- "--out=$OUT" > "$OUT/capture.log" 2>&1
! grep -Eq '^SCRIPT ERROR:|^ERROR:|^FAIL\|' "$OUT/capture.log"
(cd "$P"; sha256sum -c "$OUT/runtime-before.sha256") > "$OUT/runtime-stability.log"
ffmpeg -nostdin -i "$OUT/raw.avi" -vf fps=30 -c:v libx264 -preset fast -crf 20 -pix_fmt yuv420p -an -movflags +faststart "$OUT/ARC-Retained-Actions-720p30.mp4" > "$OUT/encode.log" 2>&1
ffmpeg -nostdin -v error -i "$OUT/ARC-Retained-Actions-720p30.mp4" -f null - > "$OUT/decode.log" 2>&1
ffprobe -v error -show_entries stream=codec_name,codec_type,width,height,avg_frame_rate,nb_frames -show_entries format=duration,size -of json "$OUT/ARC-Retained-Actions-720p30.mp4" > "$OUT/video-probe.json"
sha256sum "$OUT/ARC-Retained-Actions-720p30.mp4" > "$OUT/movie.sha256"
echo "$OUT/ARC-Retained-Actions-720p30.mp4"
