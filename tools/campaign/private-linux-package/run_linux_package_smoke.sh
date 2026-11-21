#!/usr/bin/env bash
# Isolated Linux preview evidence only, not a release builder or artifact publisher.
set -euo pipefail
umask 077
[[ $# -eq 5 ]] || { echo "usage: $0 checkout-pinned-sha editor.zip templates.tpz notices-dir fresh-evidence-dir" >&2; exit 2; }
here="$(cd "$(dirname "$0")" && pwd)"
checker="$here/check_package.py"
project="$(realpath "$1")"
editor_zip="$(realpath "$2")"
templates_zip="$(realpath "$3")"
provided="$(realpath "$4")"
out="$(realpath -m "$5")"
expected=110dc24011a2ab7df6d98664c07480efd0753ea0
stage=prerequisites
pid=
scratch=
[[ ! -e "$out" && "$out/" != "$project/"* ]]
mkdir -p "$out"
cleanup() {
  local status=$?
  if [[ -n "$pid" ]]; then kill -TERM "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  if [[ -n "$scratch" ]]; then rm -rf -- "$scratch"; fi
  if ((status)) && [[ ! -s "$out/result.log" ]]; then
    printf 'not_verified=%s\n' "$stage" >"$out/result.log"
  fi
}
trap cleanup EXIT
fail() { printf 'failed_stage=%s %s\n' "$stage" "$*" >&2; exit 1; }
say() { printf '%s %s\n' "$stage" "$*" | tee -a "$out/stages.log"; }
need() { command -v "$1" >/dev/null || fail "missing $1"; }
[[ "${ARC_PRIVATE_XVFB_SMOKE:-}" == 1 ]] || fail "explicit disposable runner opt-in required"
# Discard caller's graphical session completely. Only the internal runner below can inject.
unset DISPLAY XAUTHORITY WAYLAND_DISPLAY
[[ "$(uname -sm)" == "Linux x86_64" ]] || fail "native Linux runner required"
for bin in git sha256sum xvfb-run Xvfb xauth xdotool xwininfo unzip zip python3 file timeout stat tar; do need "$bin"; done
[[ "${ARC_PACKAGE_EXPECTED_SHA:-}" == "$expected" ]] || fail "full authorized 110dc240 commit required"
actual="$(git -C "$project" rev-parse HEAD)"
[[ "$actual" == "$ARC_PACKAGE_EXPECTED_SHA" && "$actual" == "$expected" ]] || fail "source identity mismatch"
[[ -z "$(git -C "$project" status --porcelain --untracked-files=no)" ]] || fail "source checkout dirty"
# Fail if LFS or packaging inputs have not materialized to the committed tracked bytes.
for f in project.godot export_presets.cfg THIRD_PARTY.md assets/ui/maps/pine_forest.png assets/maps/pine_forest/groundcover_layout.dat   assets/characters/original_endoskeleton/original-endoskeleton.glb assets/ui/wenrexa/reference-atlas.jpg   assets/ui/wenrexa/field-reference/player-portrait-reference.png assets/ui/wenrexa/field-reference/supply-red.png   assets/ui/wenrexa/field-reference/console-white.png assets/ui/wenrexa/field-reference/exit-white.png   assets/ui/wenrexa/Play-OFL.txt assets/ui/wenrexa/README.md assets/ui/wenrexa/field-reference/README.md; do
  [[ -s "$project/$f" && "$(git -C "$project" hash-object --no-filters "$f")" == "$(git -C "$project" rev-parse "HEAD:$f")" ]] || fail "invalid staged input $f"
done
printf 'source=%s\nengine=4.6.3.stable.official.7d41c59c4\n' "$actual" >"$out/identity.log"
printf '%s  %s\n' d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3 "$editor_zip"   3fbe2c0e2dec9d537ab9ec97bcf8da91dcf23357fc51f67092dd068d839290a8 "$templates_zip" | sha256sum -c >"$out/engine-hashes.log"
[[ "$(git hash-object --no-filters "$provided/Godot-LICENSE.txt")" == 0e3ba08d6b2e8cf435241829c96f10b74e4356fe ]]
[[ "$(git hash-object --no-filters "$provided/Godot-COPYRIGHT.txt")" == b07aaa42be2ad34862c8196f642381845f8d58ec ]]
stage=export_release
say "exact assets and pinned official distribution SHA-256 matched; local export only, no release"
scratch="$(mktemp -d "${RUNNER_TEMP:-/tmp}/arc-linux-exact.XXXXXX")"
mkdir -p "$scratch"/{engine,stage,packaged,unpacked,editor-home/{config,data,cache},runtime/{home,config,data,cache}}
# Export a clean tracked-files-only copy; do not import into the authoritative checkout.
git -C "$project" archive "$actual" | tar -x -C "$scratch/stage"
unzip -oq "$editor_zip" -d "$scratch/engine"
godot="$scratch/engine/Godot_v4.6.3-stable_linux.x86_64"
[[ "$("$godot" --version | tail -1)" == "4.6.3.stable.official.7d41c59c4" ]] || fail "engine executable version mismatch"
HOME="$scratch/editor-home" XDG_CONFIG_HOME="$scratch/editor-home/config" XDG_DATA_HOME="$scratch/editor-home/data" XDG_CACHE_HOME="$scratch/editor-home/cache"
export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME UAL_EXTRAS=0 LIBGL_ALWAYS_SOFTWARE=1 LC_ALL=C.UTF-8 GODOT_SILENCE_ROOT_WARNING=1
templates="$XDG_DATA_HOME/godot/export_templates/4.6.3.stable"
mkdir -p "$templates"
unzip -oqj "$templates_zip" templates/version.txt templates/linux_release.x86_64 -d "$templates"
gate() {
  local log="$1"; shift
  if ! "$@" >"$out/$log.log" 2>&1; then fail "$log failed (see log)"; fi
  if grep -Eq '(^|[[:space:]])(SCRIPT ERROR:|ERROR:)' "$out/$log.log"; then fail "$log reported error"; fi
}
gate import timeout -k 3 120 "$godot" --headless --path "$scratch/stage" --import
gate export timeout -k 3 110 "$godot" --headless --path "$scratch/stage" --export-release "Linux x64" "$scratch/packaged/ARC.x86_64"
[[ -x "$scratch/packaged/ARC.x86_64" && -s "$scratch/packaged/ARC.pck" ]] || fail "expected executable / sidecar missing"
file "$scratch/packaged/ARC.x86_64" | grep -E 'ELF 64-bit.*x86-64' >"$out/executable-kind.log"
python3 "$checker" pck "$scratch/packaged/ARC.pck" >"$out/pack-receipt.json"
p="$scratch/packaged"
cp "$scratch/stage/THIRD_PARTY.md" "$p/"
mkdir -p "$p/licenses"
cp "$scratch/stage"/assets/licenses/* "$provided"/Godot-{LICENSE,COPYRIGHT}.txt "$scratch/stage"/assets/ui/wenrexa/{Play-OFL.txt,README.md} "$p/licenses/"
cp "$scratch/stage/assets/ui/wenrexa/field-reference/README.md" "$p/licenses/Wenrexa-field-reference.md"
printf 'ARC private Linux package verification only\nSource: %s\nGodot: 4.6.3 stable\n' "$actual" >"$p/BUILD.txt"
python3 "$checker" notices "$p" >"$out/notice-packed.json"
(cd "$p"; sha256sum ARC.x86_64 ARC.pck) >"$out/outer-files.sha256"
(cd "$p"; zip -q -r "$scratch/ARC-private-linux.zip" .)
unzip -tq "$scratch/ARC-private-linux.zip" >"$out/archive.log"
unzip -oq "$scratch/ARC-private-linux.zip" -d "$scratch/unpacked"
(cd "$scratch/unpacked"; sha256sum -c "$out/outer-files.sha256") >"$out/unpacked-hashes.log"
cmp -s "$scratch/stage/THIRD_PARTY.md" "$scratch/unpacked/THIRD_PARTY.md" || fail "THIRD_PARTY changed in packed archive"
python3 "$checker" notices "$scratch/unpacked" >"$out/notice-unpacked.json"
(cd "$scratch"; sha256sum ARC-private-linux.zip) >>"$out/outer-files.sha256"
# No source tree in the executable's cwd. Runtime only sees its newly blank user directory.
HOME="$scratch/runtime/home" XDG_CONFIG_HOME="$scratch/runtime/config" XDG_DATA_HOME="$scratch/runtime/data" XDG_CACHE_HOME="$scratch/runtime/cache"
export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME
save="$XDG_DATA_HOME/godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json"
[[ ! -e "$save" && ! -e "$save.bak" ]] || fail "runtime home not blank"
cwd="$scratch/unpacked"
stage=bounded_profile_smoke
wid=
start_window() {
  local run="$1"
  stage="packaged_boot_$run"
  say "starting native exported executable in a private 960x600 X window"
  (cd "$cwd"; exec ./ARC.x86_64 --display-driver x11 --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x600 --position 20,20) >"$out/runtime-$run.log" 2>&1 &
  pid=$!
  # XTest is restricted to this private display's sole exported-app PID/window.
  local stop=$((SECONDS + 20))
  wid=
  while [[ "$SECONDS" -lt "$stop" ]]; do
    kill -0 "$pid" 2>/dev/null || fail "engine exited before window"
    local guess
    guess="$(timeout 2 xdotool search --onlyvisible --pid "$pid" 2>/dev/null | head -1 || true)"
    if [[ -n "$guess" ]]; then
      if timeout 2 xdotool getwindowgeometry --shell "$guess" >"$out/window-$run.log" &&
         grep -Fxq WIDTH=960 "$out/window-$run.log" && grep -Fxq HEIGHT=600 "$out/window-$run.log"; then wid="$guess"; break; fi
    fi
    sleep .2
  done
  [[ "$wid" =~ ^[0-9]+$ ]] || fail "native geometry never verified"
  timeout 3 xdotool windowfocus --sync "$wid" || fail "native focus failed"
  timeout 3 xwininfo -id "$wid" >"$out/window-info-$run.log"
  # Settled native graphics start is not proof of a menu deployment.
  sleep 2
}
click_button() {
  [[ "$(timeout 2 xdotool getwindowfocus)" == "$wid" ]] || fail "not focused on expected window"
  timeout 3 xdotool mousemove --window "$wid" "$1" "$2" click 1 || fail "native click failed"
}
expect_profile() {
  local kind="$1" number="$2" seconds="$3" label="$4" stop=$((SECONDS + $3))
  while [[ "$SECONDS" -lt "$stop" ]]; do
    kill -0 "$pid" 2>/dev/null || fail "native app exited while awaiting $kind"
    if python3 "$checker" profile "$save" "$kind" "$number" "$label" >"$out/$label.json.tmp" 2>"$out/$label.last-check.log"; then
      mv "$out/$label.json.tmp" "$out/$label.json"
      say "verified $label"
      return
    fi
    sleep .25
  done
  fail "missing verified $kind; see $label.last-check.log"
}
one_cycle() {
  local number="$1"
  start_window "$number"
  stage="menu_to_m1_$number"
  # Normal FrontMenu uses 1440x900 design. Native image is fixed to 960x600.
  click_button 231 284  # Pine mission row; never directly open a scene or load a test.
  sleep .5
  click_button 171 515  # existing Start
  expect_profile active "$number" 40 "active-$number"
  stage="pause_abandon_$number"
  sleep 1.5
  [[ "$(timeout 2 xdotool getwindowfocus)" == "$wid" ]] || fail "native Escape target lost focus"
  timeout 3 xdotool key --clearmodifiers Escape || fail "native Escape failed"
  sleep 1.5
  # FieldHud uses 1280x720 design with 30px vertical letterbox in 960x600.
  click_button 197 442  # center of original Pause Return (not settlement button / scene shortcut)
  expect_profile abandoned "$number" 24 "abandoned-$number"
  stage="native_quit_$number"
  # Allow the scene to settle after the genuine save and native Pause Return.
  sleep 2.5
  click_button 830 515  # existing front-menu Quit
  local stop=$((SECONDS + 20))
  while kill -0 "$pid" 2>/dev/null && [[ "$SECONDS" -lt "$stop" ]]; do sleep .25; done
  if kill -0 "$pid" 2>/dev/null; then fail "normal exported Quit did not exit"; fi
  wait "$pid" || fail "normal exported Quit exited nonzero"
  pid=
  if grep -Eq '(^|[[:space:]])(SCRIPT ERROR:|ERROR:)' "$out/runtime-$number.log"; then fail "export executable reported error"; fi
}
# The native input functions are only invoked by this inline private Xvfb child.
# No entry point accepts a caller-supplied DISPLAY or executes against it.
native_code="$(declare -f fail say start_window click_button expect_profile one_cycle)"
native_code+=$'\n'
read -r -d '' native_body <<'NATIVE' || true
set -euo pipefail
out="$1"; cwd="$2"; save="$3"; checker="$4"; pid=; wid=; stage=xvfb_private_ready
native_cleanup() {
  local rc=$?
  if [[ -n "$pid" ]]; then kill -TERM "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  if ((rc)); then printf "not_verified=%s\n" "$stage" >"$out/result.log"; fi
}
trap native_cleanup EXIT
[[ "${DISPLAY:-}" =~ ^:[0-9]+$ && -f "${XAUTHORITY:-}" && -s "$XAUTHORITY" ]] ||
  fail "self-created Xvfb cookie/display missing"
one_cycle 1
stage=packaged_reopen
say "fresh process will prove prior primary read via incremented sortie identity, not only boot"
one_cycle 2
NATIVE
native_code+="$native_body"
stage=private_native_driver
if ! timeout -k 5 250 env -u DISPLAY -u XAUTHORITY -u WAYLAND_DISPLAY \
  xvfb-run -a -s "-screen 0 1040x680x24 -nolisten tcp" -e "$out/private-xvfb.log" \
  bash -c "$native_code" arc-private-xvfb "$out" "$cwd" "$save" "$checker" >"$out/native-driver.log" 2>&1; then
  fail "single private Xvfb gate failed; see native-driver.log"
fi
stage=done
printf 'verified=linux_release_native_xvfb_menu_m1_abandon_reopen\nno_release_or_package_upload=true\nnot_verified=extraction_full_campaign_windows_macos_target_device_performance_first_human_play\n' >"$out/result.log"
