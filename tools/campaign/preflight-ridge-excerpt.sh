#!/usr/bin/env bash
# Opt-in runner-local capability check. No seed bytes are emitted.
set -euo pipefail
seed="${1:?same-job earned M6 seed}"
out="${2:?private evidence output directory}"
mkdir -p "$out"
tmp="$(mktemp -d)"
gate=seed
cleanup() {
  local rc=$?
  if ((rc)); then printf 'failed=%s\n' "$gate" >"$out/preflight-result.log"; fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
say() { printf '%s\n' "$*" | tee -a "$out/preflight.log"; }
gate=seed_nonempty
say "gate=$gate"
test -s "$seed"
printf 'seed_bytes=%s\n' "$(stat -c %s "$seed")" >>"$out/preflight.log"
printf 'seed_sha256=%s\n' "$(sha256sum "$seed" | cut -d' ' -f1)" >>"$out/preflight.log"
say "passed=$gate"
gate=codec_lookup
say "gate=$gate"
ffmpeg="$(command -v ffmpeg || true)"
ffprobe="$(command -v ffprobe || true)"
say "before_ffmpeg=${ffmpeg:-missing} before_ffprobe=${ffprobe:-missing}"
if [[ -z "$ffmpeg" || -z "$ffprobe" ]]; then
  gate=ubuntu_runner_trust
  # Never install outside the explicitly approved hosted opt-in lane.
  test "${ARC_ALLOW_UBUNTU_FFMPEG_INSTALL:-}" = 1
  test "${GITHUB_ACTIONS:-}" = true
  test "${RUNNER_ENVIRONMENT:-}" = github-hosted
  test "${RUNNER_OS:-}" = Linux
  . /etc/os-release
  test "$ID" = ubuntu
  test "$VERSION_ID" = 24.04
  gate=apt_candidate
  # This workflow already updated signed Ubuntu indexes when installing Xvfb.
  # Use those package indexes and system keyrings, no new sources or keys.
  export LC_ALL=C
  apt-cache policy ffmpeg >"$out/installer-policy.log" 2>&1
  version="$(awk '/^[[:space:]]*Candidate:/{print $2; exit}' "$out/installer-policy.log")"
  [[ "$version" =~ ^[0-9][0-9A-Za-z.+:~-]*$ ]]
  gate=apt_install
  say "gate=$gate apt_selected_version=$version"
  timeout -k 3 70 sudo -n env DEBIAN_FRONTEND=noninteractive apt-get \
    -o Acquire::Retries=0 -o Acquire::http::Timeout=10 -o Acquire::https::Timeout=10 \
    -o Acquire::AllowInsecureRepositories=false -o APT::Get::AllowUnauthenticated=false \
    -o DPkg::Lock::Timeout=5 --no-install-recommends -y install "ffmpeg=$version" >"$out/installer.log" 2>&1
  gate=apt_receipt
  dpkg-query -W -f='${Package} ${Version} ${Status}\n' ffmpeg >"$out/installer-receipt.log"
  [[ "$(dpkg-query -W -f='${Version}' ffmpeg)" == "$version" ]]
  ffmpeg=/usr/bin/ffmpeg
  ffprobe=/usr/bin/ffprobe
  test "$(command -v ffmpeg)" = "$ffmpeg"
  test "$(command -v ffprobe)" = "$ffprobe"
fi
gate=ffmpeg_version
say "gate=$gate resolved_ffmpeg=$ffmpeg"
timeout 5 "$ffmpeg" -version >"$out/ffmpeg-version.log" 2>&1
gate=ffprobe_version
say "gate=$gate resolved_ffprobe=$ffprobe"
timeout 5 "$ffprobe" -version >"$out/ffprobe-version.log" 2>&1
gate=libx264_available
say "gate=$gate"
timeout 5 "$ffmpeg" -hide_banner -encoders >"$out/encoders.log" 2>&1
grep -Eq '[[:space:]]libx264[[:space:]]' "$out/encoders.log"
gate=tiny_encode
say "gate=$gate"
timeout 12 "$ffmpeg" -v error -xerror -f lavfi -i testsrc2=s=64x36:r=20 -frames:v 6 \
  -an -c:v libx264 -pix_fmt yuv420p -fps_mode passthrough "$tmp/probe.mp4" >"$out/codec.log" 2>&1
gate=tiny_probe
say "gate=$gate"
timeout 8 "$ffprobe" -v error -show_streams -show_frames -of json "$tmp/probe.mp4" >"$out/codec.json" 2>>"$out/codec.log"
gate=tiny_decode
say "gate=$gate"
timeout 8 "$ffmpeg" -v error -xerror -i "$tmp/probe.mp4" -f rawvideo -pix_fmt rgb24 "$tmp/probe.rgb" >>"$out/codec.log" 2>&1
python3 - "$out/codec.json" "$tmp/probe.rgb" >>"$out/codec.log" 2>&1 <<'PY'
import json, pathlib, sys
meta=json.loads(pathlib.Path(sys.argv[1]).read_text()); stream,=meta["streams"]
assert stream["codec_name"]=="h264" and (stream["width"],stream["height"])==(64,36)
assert stream["avg_frame_rate"]=="20/1" and len(meta["frames"])==6
assert all(abs(float(row["best_effort_timestamp_time"])-i/20)<1e-6 for i,row in enumerate(meta["frames"]))
assert pathlib.Path(sys.argv[2]).stat().st_size==6*64*36*3
PY
printf 'passed=synthetic_codec_capability_only\n' >"$out/preflight-result.log"
