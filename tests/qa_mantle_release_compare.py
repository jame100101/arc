"""Compare two same-route ARC mantle skin exports made by qa_mantle_skin_probe."""
import argparse, json
from pathlib import Path
import numpy as np

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("before", type=Path)
parser.add_argument("after", type=Path)
args = parser.parse_args()

def read(path):
    return json.loads(path.read_text())

prev, new = (read(d / "surface-report.json")["records"] for d in (args.before, args.after))
assert len(prev) == len(new) == 71
assert all(a["offset"] == b["offset"] for a,b in zip(prev,new))
assert max(r["platform_l_inset_max_m"] for r in prev) > .09, "Old release penetration was not reproduced"
assert max(r["platform_l_inset_max_m"] for r in new) < .003, "Deep release penetration remains"
assert all(not any(v for key,v in r.items() if key.startswith("hand_l.") and (".head." in key or ".neck." in key)) for r in new)
assert sum(r["platform_l_vertices_gt_2mm"] > 0 for r in new) <= 4
bones = read(args.before / "geometry.json")["bones"]
left_wrist = bones.index("hand_l")
affected = {left_wrist} | {i for i,n in enumerate(bones) if n.endswith("_l") and n.startswith(("index_", "middle_", "thumb_", "ring_", "pinky_"))}
unaffected = [i for i in range(len(bones)) if i not in affected]
changed = []
for r in prev:
    path = f"pose-{r['offset']:03d}.json"
    a,b = (read(d/path) for d in (args.before,args.after))
    assert all(a[k] == b[k] for k in ("state","pos","final_xform","plant_target","plant_contact")), path
    x,y = (np.asarray(o["poses"]) for o in (a,b))
    assert np.array_equal(x[unaffected],y[unaffected]), path
    assert np.array_equal(x[left_wrist,3],y[left_wrist,3]), path
    if not np.array_equal(x,y):
        assert not a["plant_contact"][0], path
        changed.append(r["time"])
assert changed and min(changed) > .6 and max(changed) < .85
print(json.dumps({"sample_count":len(prev),"changed_count":len(changed),"changed_seconds":changed,"before_peak_m":max(r["platform_l_inset_max_m"] for r in prev),"after_peak_m":max(r["platform_l_inset_max_m"] for r in new),"skin_face_crossing_frames":0}))
