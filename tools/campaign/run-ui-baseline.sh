#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "${1:?usage: run-ui-baseline.sh PROJECT OUTPUT [--allow-missing-assets]}")"
output="$(realpath -m "${2:?set an output directory}")"
script="$(cd "$(dirname "$0")" && pwd)/check_ui_baseline.gd"
godot_bin="${GODOT_BIN:-godot}"
flags=()
if [[ "${3:-}" == --allow-missing-assets ]]; then flags+=("$3"); fi
if [[ "${ARC_UI_SKIP_XVFB:-0}" != 1 ]] && ! command -v xvfb-run >/dev/null; then
  echo "xvfb-run is required (Ubuntu: apt-get install xvfb xauth mesa-utils libgl1-mesa-dri)" >&2
  exit 2
fi
mkdir -p "$output"
for size in ${ARC_UI_SIZES:-1280x720 1280x800 1920x1080 2560x1440}; do
  dest="$output/$size"
  mkdir -p "$dest"/{data,config,cache}
  display=()
  if [[ "${ARC_UI_SKIP_XVFB:-0}" != 1 ]]; then display=(xvfb-run -a -s "-screen 0 2800x1600x24 -nolisten tcp"); fi
  LC_ALL=C.UTF-8 XDG_DATA_HOME="$dest/data" XDG_CONFIG_HOME="$dest/config" XDG_CACHE_HOME="$dest/cache" \
    LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS="${LP_NUM_THREADS:-5}" timeout "${ARC_UI_TIMEOUT:-150}" \
    "${display[@]}" "$godot_bin" --path "$project" --rendering-method gl_compatibility --audio-driver Dummy \
    --fixed-fps 30 --resolution "$size" --script "$script" -- "--output=$dest" "--size=$size" "${flags[@]}" 2>&1 | tee "$dest/engine.log"
  for image in 01_main_menu 02_forest_selected 03_training_hud 04_forest_hud 05_forest_backpack 06_forest_pause_settings; do
    test -s "$dest/$image.png"
  done
done
