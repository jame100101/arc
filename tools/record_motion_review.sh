#!/usr/bin/env bash
set -euo pipefail
ROOT=${1:-$(cd "$(dirname "$0")/.." && pwd)}
VERSION=${2:-AFTER}
DISPLAY_NUMBER=${3:-101}
OUT=${4:-$ROOT/artifacts/motion-review}
mkdir -p "$OUT" /tmp/godot-pr1-home
AUTH=$(mktemp /tmp/godot-motion-auth.XXXXXX)
xauth -f "$AUTH" add "127.0.0.1:$DISPLAY_NUMBER" . "$(mcookie)"
Xorg ":$DISPLAY_NUMBER" -config /etc/X11/xorg.conf -logfile "/tmp/godot-motion-xorg-$DISPLAY_NUMBER.log" -nolisten unix -nolisten local -listen tcp -auth "$AUTH" >"$OUT/xorg.log" 2>&1 &
XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"' EXIT
for i in {1..50}; do
  if DISPLAY="127.0.0.1:$DISPLAY_NUMBER" XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1; then break; fi
  sleep 0.1
done
DISPLAY="127.0.0.1:$DISPLAY_NUMBER" XAUTHORITY="$AUTH" HOME=/tmp/godot-pr1-home XDG_CONFIG_HOME=/tmp/godot-pr1-home XDG_DATA_HOME=/tmp/godot-pr1-home XDG_CACHE_HOME=/tmp/godot-pr1-home UAL_EXTRAS=0 \
 godot --path "$ROOT" --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution 1280x720 --write-movie "$OUT/raw.avi" -s res://tools/review_motion_continuity.gd -- --shots="$OUT" --version="$VERSION" >"$OUT/capture.log" 2>&1
ffmpeg -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -crf 19 -pix_fmt yuv420p -an -movflags +faststart "$OUT/motion_$VERSION.mp4" >"$OUT/encode.log" 2>&1
