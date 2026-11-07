# Retained movement and dual removal verification

Final frozen source: Godot 4.6.3, UAL_EXTRAS=0.

- 33/33 retained regression jobs, exactly 1,340 passing assertions, zero final errors/warnings or nonzero process exits. Controller/camera/collision/contact/traversal probes cover 30/60/120 Hz. Original expected counts were not weakened. Job list and counts: retained/job_results.json.
- Separate real-scene removal/equipment/input checks: 20/20. Four original pickups; no second-sword catalog/input/inventory entry; X/5/MMB inert; obsolete dual equip/pose requests rejected; sword/axe/spear/shield retained.
- Exact original singlehand preservation: 714 poses × 65 bones = 46,410 matrices, plus source clip/time and weapon/applicable shield transforms. Byte-identical SHA256: 8c54d43b0673a3ffa608f07b9f07ae61b8ded8e823ccf36f79d0700268998caa. This comparison does not cover changed armor mesh geometry.
- 137 runtime dependencies pinned in retained/RUNTIME_MANIFEST.json. All matched and remained unchanged through the final suite. Only five removal gameplay/UI files and the separate armor-rim mesh correction differ from published c16a0cf.
- Independent cache-free copy: fresh editor import, 120-frame main-scene startup, and 20/20 removal checks all exit 0 without errors/warnings. Logs retained/cold_*.log.

## Exclusions and limits

This is a newly defined retained-feature scope, not the previous 39-job dual-inclusive suite. Six removed-dual base jobs and dual-specific extra gates are intentionally not counted. Obsolete shared-hilt inventory expectations are not current requirements. The earlier independent body-oracle process was not rerun; the complete onehand export was independently rechecked. Early setup/preliminary runs are not used as final source-stability evidence.

The historical dual helper is restored exactly to its published hash 92dedccc927171c4f1feb808ea4d000934346359bd74323b41acb51748cb5d34; rejected wrist-lane changes are not included. Original controller, animator, body modifier, roll authoring and animation resources are unchanged. The rear armor-rim inset is about 5 mm and is independent of bone movement.

Naturalness and visual contacts are separate from these functional tests. The new native retained-actions film uses scripted input, not human play. Final video: ARC-Retained-Actions-720p30.mp4, 1280×720 H.264, 30 fps, 901 frames, 30.033333 seconds, 5,506,826 bytes, no audio. SHA256: 619453cd60dbe1547fbd52670e7ec300ff470421c30fd209464f10442e8bebc2. All 10 native input/state checks passed over 1,800 samples and 162 input events. The engine rendered 1,801 frames at 60 Hz; the file is normal-speed, not an accelerated recording. All 137 runtime pins match the selected project, and before/after source checks pass. The whole file decodes without error. The native graphics driver reports only unsupported VSync mode. Representative pickup, combat, walk/run/crouch, slide, roll and climb frames were visually reviewed. The original gameplay-camera climb view is close, not proof of perfect full-body framing every frame. See retained/media_evidence.json. No universal naturalness, zero clipping, sound, or new human-mocap claim is made.

## Reproduction

After a standard Godot editor import on a clean checkout, run `python tools/run_retained_regressions.py --project . --out /new/external/output`. The runner reproduces exactly the 33 retained jobs plus the separate 20-check removal gate and verifies source stability. A fresh validation of this portable runner passed with the same counts and all 137 runtime pins matching; see retained/portable_runner_summary.json. This runner does not recreate the external historical singlehand oracle.
