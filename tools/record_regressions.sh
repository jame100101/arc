#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p artifacts/regression_capture /tmp/godot-pr1-home
AUTH=$(mktemp /tmp/godot-pr1-auth.XXXXXX)
xauth -f "$AUTH" add 127.0.0.1:97 . "$(mcookie)"
Xorg :97 -config /etc/X11/xorg.conf -logfile /tmp/godot-pr1-xorg.log -nolisten unix -nolisten local -listen tcp -auth "$AUTH" >/tmp/godot-pr1-xorg.stdout 2>&1 &
XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"' EXIT
for i in {1..50}; do
  if DISPLAY=127.0.0.1:97 XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1; then break; fi
  sleep 0.1
done
DISPLAY=127.0.0.1:97 XAUTHORITY="$AUTH" HOME=/tmp/godot-pr1-home XDG_CONFIG_HOME=/tmp/godot-pr1-home XDG_DATA_HOME=/tmp/godot-pr1-home XDG_CACHE_HOME=/tmp/godot-pr1-home UAL_EXTRAS=0 \
 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution 1280x720 --write-movie artifacts/regression_capture/pr1_review_raw.avi -s res://tools/review_regressions.gd -- --shots="$PWD/artifacts/regression_capture" >artifacts/regression_capture/capture.log 2>&1
ffmpeg -y -i artifacts/regression_capture/pr1_review_raw.avi -c:v libx264 -preset medium -crf 19 -pix_fmt yuv420p -an -movflags +faststart artifacts/regression_capture/pr1_collision_reset_review.mp4 >artifacts/regression_capture/encode.log 2>&1
