#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
INPUT="$(realpath "$1")";OUT="$2";ROWS="${3:-0,18,30}";SIDE="${4:-}";FOCUS="${5:-wrist}";NOTE="${6:-}"
mkdir -p "$OUT";OUT="$(realpath "$OUT")"
H=$(mktemp -d /tmp/dual-witness-home.XXXXXX);AUTH=$(mktemp /tmp/dual-witness-auth.XXXXXX);D=${DUAL_WITNESS_DISPLAY:-95}
xauth -f "$AUTH" add "127.0.0.1:$D" . "$(mcookie)"
Xorg ":$D" -config /etc/X11/xorg.conf -logfile "$OUT/xorg.log" -nolisten unix -nolisten local -listen tcp -auth "$AUTH" >"$OUT/xorg.stdout" 2>&1 & XPID=$!
trap 'kill "$XPID" 2>/dev/null || true; rm -f "$AUTH"; rm -rf "$H"' EXIT
for i in {1..100};do DISPLAY="127.0.0.1:$D" XAUTHORITY="$AUTH" xrandr >/dev/null 2>&1 && break;sleep .1;done
DISPLAY="127.0.0.1:$D" XAUTHORITY="$AUTH" HOME="$H" XDG_CONFIG_HOME="$H" XDG_DATA_HOME="$H" XDG_CACHE_HOME="$H" LIBGL_ALWAYS_SOFTWARE=1 UAL_EXTRAS=0 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --resolution 1800x1000 -s res://tools/dual_sword_clearance_witness.gd -- --input="$INPUT" --out="$OUT" --rows="$ROWS" --side="$SIDE" --focus="$FOCUS" --note="$NOTE" > "$OUT/render.log" 2>&1
if grep -Eq '^SCRIPT ERROR:|^ERROR:' "$OUT/render.log";then cat "$OUT/render.log";exit 2;fi
cat "$OUT/manifest.json"
