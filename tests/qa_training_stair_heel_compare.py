"""Compare the same Training stair route before/after using two skin captures.

Run qa_training_stair_skin.gd at 60 fixed steps on each source, then run
qa_training_stair_skin_analyze.py on each evidence directory. Pass the two
directories (baseline before candidate) to this script. Scene geometry and the
default human are the existing test fixture; this is not a device/visual test.
"""
import json
import sys
from pathlib import Path

import numpy as np


def load(directory):
    route = json.loads((directory / "witness.json").read_text())
    assert not route["failures"], route["failures"]
    report = json.loads((directory / "skin-exposed-report.json").read_text())
    names = json.loads((directory / "witness-skin.json").read_text())["names"]
    bones = ("pelvis", "hand_l", "hand_r", "foot_l", "foot_r", "ball_l", "ball_r")
    ids = [names.index(name) for name in bones]
    joints = []
    for i in range(len(route["rows"])):
        frame = json.loads((directory / f"witness-pose-{i:04}.json").read_text())
        xf = np.array(frame["xf"])
        joints.append(np.array(frame["poses"])[ids, 3] @ xf[:3] + xf[3])
    assert [(f, section) for f, section, *_ in report] == [
        (row["sample"], row["section"]) for row in route["rows"]
    ]
    return route["rows"], np.array([row[2:] for row in report]), np.array(joints)


baseline, old_depth, old_joints = load(Path(sys.argv[1]))
candidate, new_depth, new_joints = load(Path(sys.argv[2]))
assert len(baseline) == len(candidate) == 196
up = np.array([row["section"] == "up" for row in baseline])
assert up.sum() == 95
for a, b in zip(baseline, candidate, strict=True):
    assert all(a[k] == b[k] for k in a.keys() - {"shot", "right_foot"}), a["sample"]
assert np.array_equal(new_depth[up], old_depth[up])
assert np.array_equal(new_depth[:, [0, 2]], old_depth[:, [0, 2]])
assert np.all(new_depth[~up, 1] <= old_depth[~up, 1] + 1e-6)
assert new_depth[~up, 1].max() < old_depth[~up, 1].max() - 0.004
assert np.array_equal(new_joints[up], old_joints[up])
unchanged = [0, 1, 2, 3, 5, 6]
pin_error = np.linalg.norm((new_joints - old_joints)[:, unchanged], axis=-1).max()
assert pin_error < 2e-6, pin_error

def second_step_peak(joints):
    return np.linalg.norm(np.diff(joints[~up, 4], n=2, axis=0), axis=1).max()

assert second_step_peak(new_joints) <= second_step_peak(old_joints) + 1e-6
print("Right downhill depth, mm:", 1000 * old_depth[~up, 1].max(),
      "->", 1000 * new_depth[~up, 1].max())
print("Right downhill >10 mm vertex-samples:", int(old_depth[~up, 3].sum()),
      "->", int(new_depth[~up, 3].sum()))
print("Ball/unchanged joint deviation, mm:", 1000 * pin_error)
print("Right ankle downhill second displacement difference (peak), mm:",
      1000 * second_step_peak(old_joints), "->", 1000 * second_step_peak(new_joints))
