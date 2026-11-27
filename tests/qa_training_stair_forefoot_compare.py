"""Compare a measured forefoot correction on real matching Training stair routes.

Run qa_training_stair_skin.gd and qa_training_stair_skin_analyze.py on each
checkout first. This does not claim continuous surface penetration volume.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np


def load(path):
    route = json.loads((path / "witness.json").read_text())
    assert not route["failures"]
    reports = json.loads((path / "skin-exposed-report.json").read_text())
    assert len(reports) == len(route["rows"]) == 196
    assert [(i, section) for i, section, *_ in reports] == [
        (row["sample"], row["section"]) for row in route["rows"]
    ]
    bones = json.loads((path / "witness-skin.json").read_text())["names"]
    poses = np.array([json.loads((path / f"witness-pose-{i:04}.json").read_text())["poses"] for i in range(196)])
    return route["rows"], bones, np.array([values for _, _, *values in reports]), poses


a, b = map(Path, sys.argv[1:3])
old, names, src, p = load(a)
new, names2, dst, q = load(b)
assert names == names2
assert all({k: v for k, v in x.items() if k != "shot"} ==
           {k: v for k, v in y.items() if k != "shot"} for x, y in zip(old, new, strict=True))
down = np.array([row["section"] == "down" for row in old])
assert np.array_equal(dst[~down], src[~down])
assert np.array_equal(dst[:, [1, 3]], src[:, [1, 3]])
assert dst[down, 0].max() < src[down, 0].max() - .002
assert dst[down, 2].sum() < .95 * src[down, 2].sum()
assert (dst[:, 0] - src[:, 0]).max() < .0005
axes = [names.index("ball_l"), names.index("ball_r")]
remaining = [i for i in range(len(names)) if i not in axes and names[i] not in {"ball_leaf_l", "ball_leaf_r"}]
assert np.array_equal(p[:, remaining], q[:, remaining])
assert np.max(np.linalg.norm(p[:, axes, 3] - q[:, axes, 3], axis=-1)) < 1e-7
assert np.array_equal(p[~down], q[~down])
delta = np.einsum("...ij,...kj->...ik", p[:, axes, :3], q[:, axes, :3])
steps = np.einsum("...ij,...kj->...ik", delta[1:], delta[:-1])
angular = np.degrees(np.arccos(np.clip((np.trace(steps, axis1=-1, axis2=-2) - 1) / 2, -1, 1)))
assert angular.max() < 9.0, angular.max()
print("left descent max mm:", src[down, 0].max() * 1000, "->", dst[down, 0].max() * 1000)
print("left descent vertex/samples >10 mm:", int(src[down, 2].sum()), "->", int(dst[down, 2].sum()))
print("maximum added depth mm:", (dst[:, 0] - src[:, 0]).max() * 1000)
print("correction angular step at 60 Hz:", angular.max(), "degrees")
