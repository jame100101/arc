# Bounded dual-sword final-pose QA

These are separate tools for the new two-swords mode. They do not test or revive
one-weapon/two-hand mode and do not alter runtime animation or weapon geometry.

## Run

From the project directory, with Godot 4.6.3, Python, NumPy and SciPy:

```sh
mkdir -p ../dual_swords_20261106/geometry /tmp/dual_qa_home
python tests/test_arm_clearance_geometry.py
python tests/test_dual_sword_geometry.py
HOME=/tmp/dual_qa_home XDG_DATA_HOME=/tmp/dual_qa_home \
XDG_CACHE_HOME=/tmp/dual_qa_home UAL_EXTRAS=0 godot --headless --path . \
--fixed-fps 60 --script res://tools/dual_sword_clearance_export.gd -- \
--out="$(realpath ../dual_swords_20261106/geometry)/snapshots.json"
python tools/dual_sword_clearance_analyze.py \
../dual_swords_20261106/geometry/snapshots.json --strict \
--out=../dual_swords_20261106/geometry/report.json
```

`--clips=idle` restricts the exporter for preliminary diagnosis. The analyzer can
select frozen rows using the same option. Nonzero strict status does not delete
the report or its failures. Check Godot output for errors even if its exit status
is zero. An export with changed source hashes is invalid and is not saved.

## Coverage and timing

The full default fixture is 396 selected snapshots over idle, walk, jog, sprint,
crouch_idle and crouch_walk. Each gait includes passive hand carry, draw, ready,
guard, guard release and a sequential right A, left A, right B, left B chain.
Windup/attack/recovery advance at actual Catalog durations and 60 Hz. The first
three links leave recovery at progress .18; the fourth completes recovery.
Checkpoints include nearest 60-Hz quarter/half points and exact phase endpoints.
This is bounded mesh sampling, not every rendered frame and not a proof of
continuous clearance. Unrecorded runtime steps still advance all modifiers.

The fixture uses the same state API as gameplay: the original ten arguments,
then `dual`, `attack_hand`, `combo_from_index`. It includes a real tree-attached
passive controller and floor. Modifier timing is manual at 60 Hz. It records
fresh `skeleton_updated` matrices after the complete modifier chain. Source
hashes include all player/game scripts, relevant animation libraries and fixture.
The full-body modifier is therefore included in every provenance check.

Both actual weapon nodes must exist and have different instance IDs. Mesh parts
are exported from each actual node, never replaced by a missing offhand alias.
Every row stores each sword's visible state, transform, actual marker positions
and explicitly hand-selected base/tip getter. Left hand contacts its own sword's
GripRight at the local origin. That naming is a mesh convention, not a shared
hilt. The old GripLeft marker is exported for completeness but is unused here.

## Contact method and classifications

The predicate is reused unchanged from arm_clearance_analyze.py: conservative
AABB/KD-tree broadphase followed by two-way non-coplanar triangle intersections.
No broadphase overlap is reported as a collision. Positive, separation and
left-sword-only injection controls run before every analysis. Additional tests
ensure the own-hilt exemption cannot hide guard, opposite hand or either forearm.

Skinned body triangles are CPU linear-blend skinned from actual weights and Skin
bindings. Body arm/hand regions use mean bone influence > .5, including fingers.
All other triangles remain in body:other, so weapon-versus-body coverage has no
unclassified holes. Rigid armor follows each final bone times inverse rest pose.

Every contact is retained in JSON, including intended contacts:

- `intended_own_hand_grip`: only TexturedGrip/GripWrap mesh surfaces within
  +/-8 cm of that sword's actual own GripRight, versus the corresponding hand
  skin. No blade, guard, pommel, opposite hand, bracer or any armor is exempted.
  This records actual surface intersections and is not an anatomical grip pass.
- `flexible_garment_interface`: shoulder straps/side ribbons from the explicit
  ArmorVisual._part spine_03 child indices 3/10 and 5/6/12/13. Only shoulder,
  upperarm or torso interfaces receive this classification. Rigid chest is
  checked separately; a weapon through textile is still a remote crossing.
- `adjacent_shoulder_skin_review`: same-side upperarm against torso skin. These
  regions meet at a shared shoulder joint; source weights and source vertex IDs
  are retained for review. This is not automatically called natural or clean.
- `adjacent_wrist_armor_review`: own rigid lowerarm cuff against hand skin. The
  anatomical adjacency is documented by ArmorUpperVisual._forearm/parts, but
  actual penetration remains a strict contact flag.
- `remote_or_rigid_crossing` and `rigid_body_armor_crossing`: unwaived contacts.

Strict mode fails for remote/rigid and same-wrist armor contacts or mismatched
blade getters. It does not erase the anatomical-review/flexible/raw grip data.
The report includes a worst exact triangle witness per non-grip pair and actual
weapon component/armor child/skin vertex weights when applicable. Counts are
intersecting triangle pairs, not depth, contact area or a visibility metric.

## Limits

This proves neither positive clearance margin, complete containment freedom,
coplanar contact classification nor collision freedom between samples. It does
not establish natural finger wrapping from a marker-perfect result. Input-driven
gameplay, unobstructed movement/traversal and no-audio checks are separate tests.
Use real engine visual evidence to inspect actual wrist/shoulder witnesses.

## Exact rendered witnesses

`tools/dual_sword_clearance_witness.sh SNAPSHOTS OUTPUT_DIR ROWS [SIDE] [FOCUS]`
replays saved final bones and BOTH weapon transforms, with all armor, in actual
Godot. `ROWS` is a comma-separated list, `SIDE` optionally forces r/l for an
inactive-hand witness, and `FOCUS` is wrist, arm or torso. Front/side panels keep
both swords visible. It is explicitly labelled exact-pose replay, not gameplay.
All modifiers are disabled, final global bones are converted to local poses,
and every position and basis axis must match the snapshot within 1e-5.
Fixture cameras opt out of project physics interpolation; otherwise the closeup
view could retain its initial camera. Saved manifest records replay errors.

Stowed weapons receive no own-hand grip exemption. Surface grip records retain
carry mode/stage so no grip acquisition is inferred during back carry or draw.
