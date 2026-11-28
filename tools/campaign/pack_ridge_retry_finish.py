#!/usr/bin/env python3
"""Require the complete ordered late take, then encode without cuts or audio."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

from PIL import Image

run = Path(sys.argv[1])
out = Path(sys.argv[2])
assert (run / "exit").read_text().strip() == "0"
assert not json.loads((run / "evidence.json").read_text())["failures"]
folder = run / "frames"
receipt = json.loads((folder / "capture.json").read_text())
fps, stride = receipt["fps"], receipt["stride"]
ticks = receipt["ticks"]
marks = receipt["markers"]
assert fps == 10 and stride == 6
assert 40 <= len(ticks) <= 330 and ticks == list(range(1, 1 + stride * len(ticks), stride))
assert [m["label"] for m in marks] == ["final_scout", "final_scout_down", "defense_complete_no_reward", "extracted_once"]
assert [m["state"]["remaining"] for m in marks[:2]] == [1, 0]
assert marks[0]["sample"] == 0 and marks[-1]["sample"] < len(ticks) - 7
assert all(x["sample"] <= y["sample"] and x["physics"] <= y["physics"] for x, y in zip(marks, marks[1:]))
files = sorted(folder.glob("frame-*.jpg"))
assert [p.name for p in files] == [f"frame-{i:04d}.jpg" for i in range(1, len(ticks) + 1)]
for path in files:
    with Image.open(path) as frame:
        assert frame.size == (1280, 800)
        frame.verify()
assert not out.exists()
subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-framerate", str(fps), "-i", str(folder / "frame-%04d.jpg"),
    "-c:v", "libx264", "-threads", "4", "-crf", "18", "-preset", "fast", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
    "-an", str(out)], check=True)
subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i", str(out), "-f", "null", "-"], check=True)
print(json.dumps({"samples": len(files), "unique": len({hashlib.sha256(p.read_bytes()).hexdigest() for p in files}),
    "seconds": len(files) / fps, "markers": marks, "sha256": hashlib.sha256(out.read_bytes()).hexdigest()}))
