#!/usr/bin/env bash
# Native exact final-input pose replay. Held frames are labelled, never presented as gameplay.
set -euo pipefail
PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
OUT=""; FREEZE=""; INPUT=""; ROWS=""; BUILD="FROZEN COMBINED SOURCE"; EXTRA=(--focus=auto --hold-frames=6)
while (($#)); do
 case "$1" in
 --out) OUT="$2"; shift 2;;
 --freeze) FREEZE="$2"; shift 2;;
 --out=*) OUT="${1#--out=}"; shift;;
 --input) INPUT="$2"; shift 2;;
 --rows) ROWS="$2"; shift 2;;
 --build) BUILD="$2"; shift 2;;
 *) echo "Unknown option: $1" >&2; exit 2;;
 esac
done
[[ -n "$OUT" && -f "$INPUT" && -n "$ROWS" && -n "$FREEZE" ]] || { echo 'Require --out NEWDIR --input protected-final-poses.json --rows EXACT_IDS --freeze ACCEPTED_MANIFEST_DIR'; exit 2; }
[[ ! -e "$OUT" ]] || { echo "Refusing to overwrite $OUT" >&2; exit 2; }
mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
HOME_DIR=/tmp/godot-arm-clearance; mkdir -p "$HOME_DIR"
AUTH=$(mktemp /tmp/dual-capture-auth.XXXXXX)
DISPLAY_NUM=${ARM_CAPTURE_DISPLAY:-168}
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
[[ "$READY" == 1 ]] || { echo "Xorg did not become ready"; exit 2; }
cd "$PROJECT"
if [[ -n "$FREEZE" ]]; then
 sha256sum -c "$FREEZE/frozen-runtime-sha256.txt" >"$OUT/frozen-runtime-precheck.log"
 sha256sum -c "$FREEZE/frozen-animation-sha256.txt" >"$OUT/frozen-animation-precheck.log"
fi
find scripts scenes -type f \( -name '*.gd' -o -name '*.tscn' \) -print0 | sort -z | xargs -0 sha256sum >"$OUT/runtime-source-sha256.txt"
sha256sum project.godot assets/animations/melee_cc0.res assets/animations/kaykit_melee_cc0.res >>"$OUT/runtime-source-sha256.txt"
sha256sum tools/record_dual_sword_residuals.{gd,sh} >"$OUT/capture-tool-sha256.txt"
sha256sum "$INPUT" >"$OUT/input-pose-sha256.txt"
DISPLAY="127.0.0.1:$DISPLAY_NUM" XAUTHORITY="$AUTH" HOME="$HOME_DIR" XDG_CONFIG_HOME="$HOME_DIR" XDG_DATA_HOME="$HOME_DIR" XDG_CACHE_HOME="$HOME_DIR" LIBGL_ALWAYS_SOFTWARE=1 UAL_EXTRAS=0 \
 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution 2400x1500 -s res://tools/record_dual_sword_residuals.gd -- "--out=$OUT" "--input=$INPUT" "--rows=$ROWS" "--build=$BUILD" "${EXTRA[@]}" >"$OUT/capture.log" 2>&1
if grep -Eq '^SCRIPT ERROR:|^ERROR:' "$OUT/capture.log"; then tail -60 "$OUT/capture.log"; exit 2; fi
find scripts scenes -type f \( -name '*.gd' -o -name '*.tscn' \) -print0 | sort -z | xargs -0 sha256sum >"$OUT/runtime-source-sha256-after.txt"
sha256sum project.godot assets/animations/melee_cc0.res assets/animations/kaykit_melee_cc0.res >>"$OUT/runtime-source-sha256-after.txt"
diff -u "$OUT/runtime-source-sha256.txt" "$OUT/runtime-source-sha256-after.txt" >"$OUT/source-stability.diff"
if [[ -n "$FREEZE" ]]; then
 sha256sum -c "$FREEZE/frozen-runtime-sha256.txt" >"$OUT/frozen-runtime-postcheck.log"
 sha256sum -c "$FREEZE/frozen-animation-sha256.txt" >"$OUT/frozen-animation-postcheck.log"
fi
echo "$OUT/manifest.json"
