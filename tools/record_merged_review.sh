#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p artifacts/corrected_capture /tmp/godot-pr1-home
AUTH=$(mktemp /tmp/godot-pr1-auth.XXXXXX)
xauth -f "$AUTH" add 127.0.0.1:98 . "$(mcookie)"
Xorg :98 -config /etc/X11/xorg.conf -logfile /tmp/godot-pr1-xorg.log -nolisten unix -nolisten local -listen tcp -auth "$AUTH" >/tmp/godot-pr1-xorg.stdout 2>&1 &
XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"' EXIT
for i in {1..50}; do
  if DISPLAY=127.0.0.1:98 XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1; then break; fi
  sleep 0.1
done
DISPLAY=127.0.0.1:98 XAUTHORITY="$AUTH" HOME=/tmp/godot-pr1-home XDG_CONFIG_HOME=/tmp/godot-pr1-home XDG_DATA_HOME=/tmp/godot-pr1-home XDG_CACHE_HOME=/tmp/godot-pr1-home UAL_EXTRAS=0 \
 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution 1280x720 --write-movie artifacts/corrected_capture/pr1_review_raw.avi -s res://tools/showcase.gd -- --shots="$PWD/artifacts/corrected_capture" >artifacts/corrected_capture/capture.log 2>&1
ffmpeg -y -i artifacts/corrected_capture/pr1_review_raw.avi -c:v libx264 -preset medium -crf 19 -pix_fmt yuv420p -an -movflags +faststart artifacts/corrected_capture/pr1_graybox_review.mp4 >artifacts/corrected_capture/encode.log 2>&1
