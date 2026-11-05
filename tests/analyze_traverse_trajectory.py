#!/usr/bin/env python3
"""Summarize TRAJECTORY logs from traverse_jitter_probe.gd (stdlib only).
Usage: python tests/analyze_traverse_trajectory.py before.log after.log
D2 is a positional second difference, not velocity or acceleration. Compare
only identical sampling rates and scenarios. Exit/landing frames are retained.
"""
import json
import math
import sys

for path in sys.argv[1:]:
    print(path)
    for line in open(path, encoding="utf-8"):
        if not line.startswith("TRAJECTORY|"):
            continue
        _, kind, payload = line.split("|", 2)
        rows = json.loads(payload)
        for bone in rows[0]["bones"]:
            peaks = []
            for i in range(2, len(rows)):
                a, b, c = (rows[j]["bones"][bone] for j in (i - 2, i - 1, i))
                d2 = math.sqrt(sum((z - 2 * y + x) ** 2 for x, y, z in zip(a, b, c)))
                peaks.append((d2, i, rows[i]["state"], rows[i]["u"]))
            peak, frame, state, progress = max(peaks)
            print(f"{kind:6} {bone:8} max_d2={peak:.5f}m frame={frame} state={state} u={progress:.3f}")
