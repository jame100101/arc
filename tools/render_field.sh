#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
SCRIPT=${1:-tools/field_preview.gd}
OUT=${2:-$PWD/artifacts/field-run/preview}
DN=${3:-121}
SIZE=${4:-1280x720}
mkdir -p "$OUT" /tmp/godot-pr1-home
AUTH=$(mktemp /tmp/godot-field-auth.XXXXXX)
xauth -f "$AUTH" add "127.0.0.1:$DN" . "$(mcookie)"
Xorg ":$DN" -config /etc/X11/xorg.conf -logfile "/tmp/godot-field-xorg-$DN.log" -nolisten unix -nolisten local -listen tcp -auth "$AUTH" >"$OUT/xorg.log" 2>&1 &
XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"' EXIT
for i in {1..50}; do
 if DISPLAY="127.0.0.1:$DN" XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1; then break; fi
 sleep 0.1
done
DISPLAY="127.0.0.1:$DN" XAUTHORITY="$AUTH" HOME=/tmp/godot-pr1-home XDG_CONFIG_HOME=/tmp/godot-pr1-home XDG_DATA_HOME=/tmp/godot-pr1-home XDG_CACHE_HOME=/tmp/godot-pr1-home UAL_EXTRAS=0 \
 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution "$SIZE" --write-movie "$OUT/raw.avi" -s "res://$SCRIPT" -- --out="$OUT" >"$OUT/capture.log" 2>&1
if [ -f "$OUT/raw.wav" ]; then
 ffmpeg -v error -y -i "$OUT/raw.avi" -i "$OUT/raw.wav" -c:v libx264 -crf 19 -preset fast -pix_fmt yuv420p -c:a aac -b:a 160k -shortest -movflags +faststart "$OUT/field_run.mp4"
else
 ffmpeg -v error -y -i "$OUT/raw.avi" -c:v libx264 -crf 19 -preset fast -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart "$OUT/field_run.mp4"
fi
