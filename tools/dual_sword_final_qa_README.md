# Combined dual-sword verification

This is current QA for the generic inventory-to-hand presentation, original
protected body motion and independent swords. It is not a physical back draw.
Recorded JSON/images/movies belong outside the repository. No runtime source is
modified by these commands. Requirements: Godot4.6.3, Python3, NumPy, SciPy.
Native replay additionally requires Xorg/xauth and OpenGL.

## Distinct exporter and immutable regression dependencies

Use `tools/dual_sword_combined_export.gd` for geometry. It records every actual
modifier update, waits for public readiness before guard/attacks (240-update
bound), and exports final65-bone poses, same-frame pre-dual source poses, both
real weapon transforms, visibility, actual material alpha, palm errors, raw and
rendered world transforms. It does not inject controller inputs; this is a
modifier fixture. The actual-input movie/observer is separate evidence.

Do not replace `tests/test_dual_sword_final_qa_export.gd` with this exporter:
existing B-handoff regression depends on that separately pinned test file.
The combined exporter is a distinct read-only enrichment; its idle337 final
poses and404 ordered updates were checked against the exact capture exporter.

## Source and predicate controls

Freeze and hash runtime/assets before capture and verify afterward. The exported
source hashes must match before rendering. The witness enforces captured runtime
and asset hashes. The authoritative137-file combined manifest is additional
provenance, not replaced by a matching helper hash alone.

```sh
OUT="$(realpath -m ../combined-qa)"
mkdir -p "$OUT"
export HOME=/tmp/godot-arm-clearance
export XDG_CONFIG_HOME="$HOME" XDG_DATA_HOME="$HOME" XDG_CACHE_HOME="$HOME"
export UAL_EXTRAS=0
python tests/test_arm_clearance_geometry.py
python tests/test_dual_sword_geometry.py
python tests/test_dual_sword_final_geometry.py
```

## Six fresh acquisitions plus continuous four-cut chains

A single legacy six-gait loop retains existing equipment after the first gait.
It is useful for ordered chains but does not prove six fresh acquisitions.
Run each gait in a fresh Godot process. Do not synthesize pose discontinuities
or count transitions between processes as consecutive motion.

```sh
for GAIT in idle walk jog sprint crouch_idle crouch_walk; do
  godot --headless --path . --fixed-fps 60 \
    --script res://tools/dual_sword_combined_export.gd -- \
    --clips="$GAIT" --out="$OUT/$GAIT.json" \
    --temporal-out="$OUT/${GAIT}_ordered_updates.json" \
    > "$OUT/${GAIT}_export.log" 2>&1
  python tools/dual_sword_visible_mesh_analyze.py "$OUT/$GAIT.json" \
    --project . --out="$OUT/${GAIT}_mesh.json"
  python tools/dual_sword_temporal_context.py "$OUT/$GAIT.json" \
    --out="$OUT/${GAIT}_motion.json"
done
```

Use Godot's actual option spelling `--fixed-fps 60` (space between option/value).
Each fresh gait has337 enabled geometry poses and404 updates in this schedule.
The ordered all-six-gait run has2022 enabled poses and2424 updates. Counts are
not additive unique coverage when the same idle/chain poses appear in both.
Keep source/coverage reports and inspect native errors even after exit0.

## Actual-input episodes, visibility and source residuals

Use the recorder's final60Hz observer output from its exact frozen movie run;
verify its runtime hashes. It includes pending interruption, original seated
slide, complete roll, jump, vault, mantle, push and recovery. Preserve every
partially transparent weapon frame and at least six updates after readiness.
A headless preflight is not the final movie timestamp source. Reuse its geometry
only after exact per-row bone/weapon/visibility/alpha equivalence is established.

```sh
INPUT=/absolute/path/to/protected-final-poses.json
python tools/dual_sword_visible_mesh_analyze.py "$INPUT" --project . \
  --out="$OUT/actual_mesh.json"
python tools/dual_sword_temporal_context.py "$INPUT" \
  --out="$OUT/actual_motion.json"
python tools/dual_sword_source_contacts.py "$INPUT" --project . \
  --reports "$OUT/actual_mesh.json" --out="$OUT/source_contacts.json"
```

The mesh checker uses the unchanged non-coplanar triangle predicate. It tests
full visible sword meshes, final LBS body and actual rigid armor, including each
cuff against its own forearm. It omits only a weapon whose actual node visibility
is false. Every partial-alpha component remains fully checked; a still-visible
alpha-zero node is conservatively retained too. The only intended contact class
is the own hand against its own textured hilt/wrap within8cm of GripRight.
Guard, pommel, opposite hand, forearm and all rigid armor remain strict.
Every actual visible own-hilt skin contact is separately recorded. Marker-only
alignment does not prove contact or natural anatomy.

The source comparison reposes the same meshes with captured pre-dual bones.
It compares actual counts, not labels. It is for non-sword contacts only; a
source hand pose does not define a legitimate alternative held-weapon pose.
Do not waive a changed garment/head contact just because another source contact
exists. Keep exact counts and native location/severity review.

## Temporal interpretation and exact native witnesses

The context analyzer retains7.5cm/25-degree absolute flags, including original
body transport and fast motion. These are inspection budgets, not universal
anatomical laws. Active striking paths are not blanket-smoothed or capped.
Inspect neighboring actual velocities/rotations, shoulder/chest-relative motion,
original source and rigid hand-to-weapon transforms. Readiness edges, first
visibility and post-climb reacquisition are separate from active cuts.
Anatomical projection angles are not independent Euler joint limits. Verify
pronounced bends in native views rather than passing them because no mesh crosses.

```sh
DUAL_WITNESS_DISPLAY=105 bash tools/dual_sword_clearance_witness.sh \
  "$INPUT" "$OUT/witness" 0,36,48 "" wrist
# Use final argument 'head' instead of 'wrist' for the source-overlap detail.
```

Witnesses replay exact final bones, real swords, actual material alpha and armor;
they are pose-source replays, not gameplay. World height/orientation are preserved,
onlyX/Z are centered, and the reference floor stays atY0. The whole-body cameras
frame body and weapon endpoints. Verify replay error<1e-5 and inspect output pixels.
Current combat phase/mode must not be confused with stale last-acquisition metadata.

## Historical tools and acceptance limits

`dual_sword_acquisition_gate.py` and `dual_sword_grasp_proof.py` are HISTORICAL
physical-draw diagnostics. In particular acquired-while-combat-disabled and
mount-to-hand assumptions are not current inventory-presentation requirements.
Do not invoke them as current acceptance gates or silently weaken their tests.
Legacy shared-hilt/two-hand fixtures are also not passing current-mode evidence.

No single tool grants acceptance. Retain all original body/armor contacts,
changed covered garment-rim contacts, visible source-overlap residuals, absolute
speed flags and anatomical limitations. Zero sampled weapon crossings is not
zero clipping, positive air gap, containment freedom, between-frame collision
freedom, or universal naturalness. A runtime change invalidates evidence unless
exact source/pose equivalence is separately proved for the relevant scope.
