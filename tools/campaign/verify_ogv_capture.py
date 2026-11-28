#!/usr/bin/env python3
"""Audit Godot Movie Maker Theora holds and an optional normalized CFR MP4."""

import argparse
from fractions import Fraction
import json
from pathlib import Path
import subprocess
import sys


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def ogg_movie(path):
    """Count packet slots, including zero-byte Theora repeats FFmpeg doesn't show."""
    streams = {}
    with path.open("rb") as source:
        while header := source.read(27):
            require(len(header) == 27 and header[:5] == b"OggS\0", "invalid Ogg page header")
            flags, count = header[5], header[26]
            serial = int.from_bytes(header[14:18], "little")
            sequence = int.from_bytes(header[18:22], "little")
            granule = int.from_bytes(header[6:14], "little", signed=True)
            lacing = source.read(count)
            require(len(lacing) == count, "truncated Ogg lacing table")
            payload = source.read(sum(lacing))
            require(len(payload) == sum(lacing), "truncated Ogg page payload")
            if serial not in streams:
                require(sequence == 0 and flags & 2, "missing Ogg stream start")
                kind = {b"\x80theora": "theora", b"\x01vorbis": "vorbis"}.get(payload[:7])
                require(kind is not None, "unexpected Ogg stream")
                streams[serial] = {
                    "kind": kind, "pages": 0, "eos": False, "granule": None,
                    "sizes": [], "pending": 0, "continued": False,
                }
            entry = streams[serial]
            require(sequence == entry["pages"] and not entry["eos"], "invalid Ogg page sequence")
            require(bool(flags & 1) == entry["continued"], "invalid Ogg packet continuation")
            entry["pages"] += 1
            for size in lacing:
                entry["pending"] += size
                entry["continued"] = size == 255
                if size < 255:
                    entry["sizes"].append(entry["pending"])
                    entry["pending"] = 0
            if flags & 4:
                require(not entry["continued"] and granule >= 0, "incomplete Ogg stream end")
                entry["eos"] = True
                entry["granule"] = granule
    require(sorted(s["kind"] for s in streams.values()) == ["theora", "vorbis"],
            "expected one Theora and one Vorbis stream")
    require(all(s["eos"] for s in streams.values()), "missing Ogg end-of-stream")
    video = next(s for s in streams.values() if s["kind"] == "theora")
    audio = next(s for s in streams.values() if s["kind"] == "vorbis")
    require(len(video["sizes"]) > 3 and min(video["sizes"][:4]) > 0,
            "missing Theora headers or first picture")
    require(len(audio["sizes"]) > 3 and min(audio["sizes"][:3]) > 0, "missing Vorbis headers")
    return video["sizes"][3:], audio["granule"]


def probe(path, *args):
    result = subprocess.run(
        ["ffprobe", "-v", "error", *args, "-of", "json", str(path)],
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    )
    require(not result.stderr, "ffprobe reported decode errors: " + result.stderr.decode(errors="replace")[:300])
    return json.loads(result.stdout)


def video_clock(path, expected_fps, expected_indices):
    # Integer timestamps avoid accumulated round-off over long masters.
    data = probe(path, "-select_streams", "v:0", "-show_streams", "-show_frames",
                 "-show_entries", "stream=codec_name,width,height,time_base:frame=best_effort_timestamp")
    info = data["streams"][0]
    stamps = [frame["best_effort_timestamp"] for frame in data["frames"]]
    require(len(stamps) == len(expected_indices),
            f"{path.name}: decoded {len(stamps)} pictures; expected {len(expected_indices)}")
    den = Fraction(info["time_base"])
    for tick, index in zip(stamps, expected_indices):
        require(int(tick) * den == Fraction(index, expected_fps),
                f"{path.name}: decoded timestamp does not match expected slot {index}")
    return info


def audio_clock(path, expected_samples, sample_rate, codec, tolerance_samples=0):
    info = probe(path, "-select_streams", "a:0", "-show_streams",
                 "-show_entries", "stream=codec_name,sample_rate,channels,start_pts,time_base,duration_ts")["streams"][0]
    require(info["codec_name"] == codec and int(info["channels"]) == 2 and int(info["sample_rate"]) == sample_rate,
            f"{path.name}: expected {codec} {sample_rate} Hz stereo")
    # AAC may include priming/padding; require a start at zero or within one AAC frame.
    den = Fraction(info["time_base"])
    start = int(info["start_pts"]) * den * sample_rate
    duration = int(info["duration_ts"]) * den * sample_rate
    require(abs(start) <= tolerance_samples and abs(duration - expected_samples) <= tolerance_samples,
            f"{path.name}: unexpected audio timeline (start {start}, duration {duration} samples)")
    return info


def audit(native, normalized, fps, sample_rate):
    require(fps > 0 and sample_rate > 0 and sample_rate % fps == 0,
            "sample rate must be divisible by the requested FPS")
    slots, end_sample = ogg_movie(native)
    samples = len(slots) * (sample_rate // fps)
    require(end_sample == samples, "Vorbis final granule does not match movie slot count")
    filled = [i for i, size in enumerate(slots) if size]
    source = video_clock(native, fps, filled)
    require(source["codec_name"] == "theora", "unexpected native video codec")
    audio_clock(native, samples, sample_rate, "vorbis")
    report = {
        "fps": fps, "logical_frames": len(slots),
        "native_pictures": len(filled), "native_repeat_frames": len(slots) - len(filled),
        "native_tail_repeat_frames": len(slots) - 1 - filled[-1],
        "native_stereo_samples_per_channel": samples,
        "native_bytes": native.stat().st_size,
        "resolution": [source["width"], source["height"]],
    }
    if normalized is not None:
        target = video_clock(normalized, fps, range(len(slots)))
        require(target["codec_name"] == "h264", "unexpected normalized video codec")
        require([target["width"], target["height"]] == report["resolution"], "normalized movie was resized")
        audio_clock(normalized, samples, sample_rate, "aac", tolerance_samples=1024)
        report["normalized_decoded_frames"] = len(slots)
        report["normalized_bytes"] = normalized.stat().st_size
    return report


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("native", type=Path, help="finalized native OGV")
    cli.add_argument("--mp4", type=Path, help="normalized H.264/AAC MP4 to cross-check")
    cli.add_argument("--fps", type=int, default=30)
    cli.add_argument("--sample-rate", type=int, default=48000)
    args = cli.parse_args()
    try:
        result = audit(args.native, args.mp4, args.fps, args.sample_rate)
    except (ValueError, IndexError, OSError, KeyError, subprocess.CalledProcessError) as exc:
        print(f"OGV capture not accepted: {exc}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
