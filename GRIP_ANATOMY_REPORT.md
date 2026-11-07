# Anatomical grip correction: current status

## Corrected acceptance criteria

The first helper incorrectly required both palm-long axes to equal weapon +X. The isolated-hand pictures did not validate that constraint. Whole-body replay exposed a left wrist bend of 136.5 degrees and right bend above 107 degrees. These were visible faults, not acceptable variation. The old fixed-edge-plane study is retained as historical diagnostic evidence, not as a passing result.

A natural handshake grip carries the shaft diagonally through the palm toward the thumb/index web. Neither exact palm-to-edge equality nor exact index-to-shaft equality is now a pass condition. The leading edge is controlled by the weapon path; the closed hands must remain in an explicitly authored relationship to that rigid weapon, without freely chasing their shoulders.

## Current experimental calibration

`MeleeGripAnatomy` now uses right incline 35 degrees and left incline 25 degrees with a fixed opposing-oblique roll of 135 degrees for sword and 105 degrees for axe. Additional authored adjustment remains bounded to +/-10 degrees. The helper derives distal, indexward, and dorsal axes from the actual UBC rest bones.

The inside web surface is measured from actual closed-hand LBS vertices at approximately distal 80 mm, indexward 65 mm, dorsal -12 mm. The shaft center lies one actual grip radius toward the palm from that surface. Its diagonal line is evaluated at indexward 20 mm to define the grip marker. Sword radius is 18 mm; axe radius is 20 mm. This replaces the old fixed 87 mm / 25 mm two-hand offset. One-hand, shield, and carry contact definitions remain unchanged.

Four fingers close toward the cylinder in their own anatomical flexion planes with `wrap_fingers`, applied after initial curl and before thumb opposition. This is not a guarantee of all-surface clearance.

## Verification completed

- `tests/melee_grip_anatomy_qa.gd`: 1,466 passing frame/offset assertions (including the weapon-specific axe frame). Tests now allow the authored diagonal grip and no longer assert the incorrect zero-degree relationship.
- `tests/test_melee_motion.gd`: independent measurement derives the new two-hand web contact from rest bones and kind/radius; it never imports the runtime helper. Single-hand, shield, and carry retain their prior measurement. Parse check passed. The parent subsequently reported the complete motion regression at 118/118 over 2,558 sampled frames.
- `tools/arm_clearance_grip_check.py`: same independent measurement, unchanged 3 mm threshold. The complete-fit 275-snapshot calibration probe had 375 checked hand frames and zero marker failures; maximum errors were 0.000000211 m right and 0.000000240 m left.
- Real full-body/hand replay of the complete-fit probe is under `/tmp/grip_calibrated_fullfit_render/stills/`.

## What is not validated

Marker attachment does not establish acceptable wrist articulation, finger contact, skin clearance, cuff clearance, or animation. The final complete-fit probe reported maximum wrist-axis angles of sword R75.91 / L71.65 degrees and axe R69.19 / L69.42 degrees after the explicit axe support roll changed from 135 to 105 degrees. These measurements show improvement, not an anatomical or all-geometry pass. Local web skin enters the grip by roughly 1–2.5 mm. Final sword attack p=0.5 actual distal-finger skin shows contact for the right index/middle/ring fingers and a 1.54 mm minimum gap for the little finger; the axe little finger is in contact. There is no obvious floating right-hand grip in that representative frame. Distal skin nevertheless enters the cylindrical handle by 3–7 mm in several fingers and up to approximately 9.7 mm at the axe index finger. The relatively straight distal phalanges remain a visual limitation. No further finger-pose change was made after this review; do not claim all-surface clearance.

The three initial candidate tests in `tools/probe_grip_candidates.gd` froze weapon position before solving arms. Their reach failures are not representative of the later complete-fit runtime, which recomputes rigid weapon translation for the new wrist offsets. Do not mix those diagnostics with complete-fit evidence.

## Audit tools

`tools/audit_melee_grip_anatomy.py INPUT --out REPORT` derives axes independently from skin inverse binds and measures final hand transforms plus real web-region vertices. Its angle columns are observations, not fixed pass criteria. Add `--geometry-output PATH` for an isolated real-mesh witness, rendered with `tools/grip_anatomy_closeups.gd -- --geometry=PATH --out=DIR`.

Latest complete-fit input: `../real_motion_correction_20261106/final_quick/snapshots.json`. The rendered `calibrated_grip_probe` stills precede the final axe support-roll change and must not be mislabeled final. Source hashes are preserved in the bundle. Later runtime changes require a fresh export.
