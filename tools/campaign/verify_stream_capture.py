#!/usr/bin/env python3
"""Verify a bounded ARC Ridge Movie Maker stream and its live transcode."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy.io import wavfile
from scipy.signal import fftconvolve, find_peaks, resample_poly


def require(condition, label):
    if not condition:
        raise ValueError(label)


def ffprobe(path, kind):
    r = subprocess.check_output(
        ["ffprobe", "-v", "error", "-select_streams", kind,
         "-show_streams", "-show_packets", "-show_entries",
         "stream=codec_name,width,height,sample_rate,channels:packet=pts_time", "-of", "json", path])
    data = json.loads(r)
    return data["streams"][0], np.array([float(p["pts_time"]) for p in data["packets"]])


def first_decoded_audio_time(path):
    # AAC may publish a negative priming packet; the decoder discards those
    # samples. Locate its first actual PCM frame instead of the first packet.
    native = subprocess.check_output(
        ["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_frames",
         "-show_entries", "frame=best_effort_timestamp_time", "-of", "json", path])
    return float(json.loads(native)["frames"][0]["best_effort_timestamp_time"])


def timings(r, s, fps=30):
    require(len(r) == len(s) and len(r) >= fps, "video frame count differs")
    for series in (r, s):
        error = np.max(np.abs((series - series[0]) - np.arange(len(series)) / fps))
        require(error < 0.001, "video packet timeline gap or duplicate timestamp")


def accepted_shots(data, route):
    require(data["failures"] == [], "game route not accepted")
    shots = data["shots"]
    require(isinstance(shots, list) and bool(shots), "no ammunition decrement evidence")
    require(all(type(shot["frame"]) is int and shot["frame"] >= 0 for shot in shots),
            "invalid movie frame marker")
    require(all(a["frame"] < b["frame"] for a, b in zip(shots, shots[1:])),
            "shot markers must be distinct and ordered")
    require(all(type(shot["ammo"]) is int and shot["ammo"] >= 0 for shot in shots),
            "invalid loaded ammo trace")
    if route == "preflight":
        require([s["ammo"] for s in shots] == [23, 22], "two-shot preflight not accepted")
    else:
        before, after = data["ammo_start"], data["ammo_end"]
        require(type(before) is int and type(after) is int and 0 <= after < before,
                "invalid capture magazine endpoints")
        require([s["ammo"] for s in shots] == list(range(before - 1, after - 1, -1)),
                "noncontiguous magazine trace; no-reload sortie or marker count mismatch")
    return shots


def stereo(path, source, shots, start_relative):
    raw = subprocess.check_output(["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i",
                                   path, "-map", "0:a:0", "-c:a", "pcm_s16le", "-f", "s16le", "-"])
    x = np.frombuffer(raw, dtype="<i2").reshape(-1, 2).astype(float) / 32768
    mono = x.mean(axis=1)
    power = fftconvolve(mono * mono, np.ones(len(source)), mode="valid")
    corr = fftconvolve(mono, source[::-1], mode="valid") / (np.sqrt(np.maximum(power, 1e-8)) * np.linalg.norm(source))
    peaks, _ = find_peaks(np.where(power > 0.45, corr, 0), height=0.55, distance=1680)
    require(len(peaks) == len(shots),
            f"{Path(path).name}: expected {len(shots)} sourced sounds, found {len(peaks)}")
    out = []
    for shot, at in zip(shots, peaks):
        rms = np.sqrt(np.mean(x[at:at + len(source)] ** 2, axis=0))
        require(float(min(rms)) > 0.002, "one stereo channel is silent")
        sec = at / 48000 + start_relative
        err = sec - int(shot["frame"]) / 30
        require(abs(err) < 0.075, f"{Path(path).name}: shot onset lies outside the 75 ms capture guard")
        out.append({"seconds": round(sec, 6), "event_offset_ms": round(err * 1000, 3),
                    "match": round(float(corr[at]), 4),
                    "rms_dbfs": [round(float(20 * np.log10(y)), 2) for y in rms]})
    return out


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("raw", type=Path)
    p.add_argument("encoded", type=Path)
    p.add_argument("game_events", type=Path)
    p.add_argument("reference_wav", type=Path)
    p.add_argument("--route", choices=("preflight", "sortie"), default="preflight",
                   help="sortie accepts all observed no-reload magazine decrements; old preflight stays strict")
    args = p.parse_args()

    data = json.loads(args.game_events.read_text())
    shots = accepted_shots(data, args.route)
    sr, wave = wavfile.read(args.reference_wav)
    require(sr == 44100 and wave.shape[1] == 2, "unexpected authored audio format")
    source = resample_poly(wave.astype(float), 160, 147, axis=0).mean(axis=1)[:3840] / 32768.0

    report = {}
    timestamps = []
    for name, path, vcodec, acodec in [("raw", args.raw, "mjpeg", "pcm_s16le"),
                                       ("encoded", args.encoded, "h264", "aac")]:
        v, pts = ffprobe(path, "v:0")
        a, _ = ffprobe(path, "a:0")
        require(v["codec_name"] == vcodec and a["codec_name"] == acodec, "capture codec mismatch")
        require(a["sample_rate"] == "48000" and int(a["channels"]) == 2, "expected 48 kHz stereo")
        require(len(pts) >= 30 and all(shot["frame"] < len(pts) for shot in shots),
                "shot outside the recorded video timeline")
        timestamps.append(pts)
        report[name] = {"frames": len(pts), "resolution": [v["width"], v["height"]],
                        "seconds": round(len(pts)/30, 6), "bytes": path.stat().st_size,
                        "sha256": hashlib.file_digest(path.open("rb"), "sha256").hexdigest(),
                        "shots": stereo(path, source, shots, first_decoded_audio_time(path) - pts[0])}

    timings(*timestamps)
    require(report["raw"]["resolution"] == report["encoded"]["resolution"], "capture resized unexpectedly")
    drift = [round(1000 * (b["seconds"] - a["seconds"]), 3)
             for a, b in zip(report["raw"]["shots"], report["encoded"]["shots"])]
    require(max(abs(x) for x in drift) < 45.0, "transcode introduced >45 ms A/V drift")
    report["added_shot_offset_ms"] = drift
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, IndexError, TypeError, subprocess.CalledProcessError) as exc:
        raise SystemExit(f"CAPTURE NOT VERIFIED: {exc}") from None
