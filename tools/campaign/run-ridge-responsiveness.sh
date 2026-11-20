#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "${1:?exact clean checkout}")"
seed_file="$(realpath "${2:?earned M6 primary profile}")"
out="$(realpath -m "${3:?new output path}")"
engine="$(realpath "${GODOT_BIN:?official Godot 4.6.3}")"
sha="${ARC_PROBE_SHA:?exact expected source SHA}"
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] && [[ "$(git -C "$project" rev-parse HEAD)" == "$sha" ]]
test -z "$(git -C "$project" status --porcelain --untracked-files=no)"
[[ "$("$engine" --version | tail -1)" == 4.6.3.stable.official.7d41c59c4 ]]
command -v xvfb-run >/dev/null
test ! -e "$out"
mkdir -p "$out"
work="$(mktemp -d "$out/.runtime.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{home,data,cache,config}
install -D "$seed_file" "$work/data/godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json"
{
  printf 'source %s\n' "$sha"
  printf 'seed SHA256 '; sha256sum "$seed_file" | cut -d' ' -f1
  printf 'engine '; "$engine" --version
  printf 'renderer Compatibility, X11/Xvfb, software Mesa, 960x540, normal render loop\n'
} > "$out/identity.txt"
export HOME="$work/home" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_CONFIG_HOME="$work/config"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4 LC_ALL=C.UTF-8

# timeout watches this job's process group only. Internal granular watchdog
# observes the log of this one probe; do not sweep other process names.
timeout -k 2 45 xvfb-run -a -s '-screen 0 960x540x24 -nolisten tcp' "$engine" \
  --path "$project" --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 \
  --audio-driver Dummy --resolution 960x540 --max-fps 30 --disable-vsync --log-file "$work/godot.log" \
  --script res://tools/campaign/probe_ridge_responsiveness.gd -- "--output-dir=$out" "--evidence=$out/result.json" \
  > "$out/probe.log" 2>&1 &
p=$!
while kill -0 "$p" 2>/dev/null; do
  if grep -q '"phase":"before_start"' "$out/probe.log"; then
    age=$(( $(date +%s) - $(stat -c %Y "$out/probe.log") ))
    if ((age >= 9)); then
      printf 'RIDGE_PROBE_WATCHDOG no observable resume (age=%ss)\n' "$age" > "$out/watchdog.log"
      kill -TERM "$p" 2>/dev/null || true
      break
    fi
  fi
  sleep 0.25
done
rc=0
wait "$p" || rc=$?
if ((rc != 0)) || [[ -e "$out/watchdog.log" ]]; then tail -24 "$out/probe.log"; exit 1; fi
if grep -Eq '^SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$out/probe.log"; then exit 1; fi
grep -Eq '^RIDGE_PROBE_RESULT\|RENDERED\|[1-9][0-9]*\|0$' "$out/probe.log"
for artifact in result.json 01-ridge-start.png 02-ridge-moved.png; do test -s "$out/$artifact"; done
printf 'Ridge normal-render responsiveness probe completed.\n'
