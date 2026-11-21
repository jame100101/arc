#!/usr/bin/env bash
set -euo pipefail
source_tree="$(realpath "${1:?usage: run-ridge-preview-once.sh EXACT_PROJECT NEW_OUTPUT [--geometry-only]}")"
out="$(realpath -m "${2:?set a new output directory}")"
mode="${3:-render}"
godot="$(realpath "${GODOT_BIN:?set official Godot 4.6.3 binary}")"
fixture="$(dirname "$(realpath "$0")")/capture_ridge_preview.gd"
[[ "$mode" == render || "$mode" == --geometry-only ]]
test ! -e "$out"
case "$out/" in "$source_tree/"*) echo "Output must be outside the read-only checkout." >&2; exit 2;; esac
test "$(sha256sum "$source_tree/scenes/maps/ridge_outpost.tscn" | awk '{print $1}')" = 7394c39d26a780ea32bc8504463d720c8e573367e39f21635dbec450a113dec8
if [[ "$mode" == render ]]; then
  command -v xvfb-run >/dev/null || { echo 'Isolated xvfb-run is required; no existing desktop is used.' >&2; exit 2; }
fi
mkdir -p "$out"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/arc-ridge-thumbnail.XXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp"/{project,home,data,config,cache}
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4 LC_ALL=C.UTF-8
test "$("$godot" --version | tail -1)" = 4.6.3.stable.official.7d41c59c4
# Never import or write generated UID/cache files into the supplied source.
tar -C "$source_tree" --exclude='./.git' --exclude='./.godot' --exclude='./artifacts' -cf - . | tar -C "$tmp/project" -xf -
test ! -e "$tmp/project/override.cfg"
timeout 150 "$godot" --headless --path "$tmp/project" --import > "$out/import.log" 2>&1
if grep -Eq '^ERROR:|SCRIPT ERROR:' "$out/import.log"; then exit 1; fi
args=(--path "$tmp/project" --fixed-fps 60 --script "$fixture")
if [[ "$mode" == --geometry-only ]]; then
  timeout 30 "$godot" --headless "${args[@]}" -- --geometry-only > "$out/capture.log" 2>&1
  grep -Fxq 'RIDGE_PREVIEW_GEOMETRY_ONLY|PASS|no pixels' "$out/capture.log"
else
  timeout 55 xvfb-run -a -s '-screen 0 1200x720x24 -nolisten tcp' "$godot" --display-driver x11 \
    --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --resolution 960x480 \
    "${args[@]}" -- "--output=$out/ridge_outpost.png" > "$out/capture.log" 2>&1
  grep -Fq 'RIDGE_PREVIEW_READY_FOR_REVIEW|' "$out/capture.log"
  test -s "$out/ridge_outpost.png"
  python3 - "$out/ridge_outpost.png" <<'PYPNG'
from pathlib import Path
import struct,sys
hdr=Path(sys.argv[1]).read_bytes()[:24]
assert hdr[:8]==bytes.fromhex("89504e470d0a1a0a") and hdr[12:16]==b"IHDR"
assert struct.unpack(">II",hdr[16:24])==(960,480)
PYPNG
  sha256sum "$out/ridge_outpost.png" > "$out/image.sha256"
fi
if grep -Eq '^ERROR:|SCRIPT ERROR:|RIDGE_PREVIEW\|FAIL\|' "$out/capture.log"; then exit 1; fi
