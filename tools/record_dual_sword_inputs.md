# Assertion recorder and earlier review recipe

The unsuffixed recorder/observer are retained byte-for-byte because the current
pending-roll assertion inherits them. The older 1080p review recipe below is
not the delivered final720p film. Use [the separate final presentation recipe](record_dual_sword_inputs_capture.md)
for the named capture fork, display template and current residual workflow.
Do not replace these unsuffixed GDScript dependencies with the capture fork.

---

# Dual swords: actual-input and multiview evidence

`record_dual_sword_inputs.gd` instantiates the original `field_run.tscn`. It routes physical key and mouse input events through ordinary gameplay. It is **automated input, not human gameplay**. Separately labelled front, side and closeup views use review cameras.

Disclosed fixtures: initial-position teleports, camera resets, all nine armor slots equipped, training-target health reset. The crouch-walking chain starts in the clear central lane so a perimeter wall does not interrupt it. Both swords and other weapons are picked up by holding E. Inventory opens via Tab. No inventory injection, attack method calls, animation seeks, phase writes, damage injection or player-stat refill.

Compact and full route durations and assertion counts are measured from the accepted runtime, including visible staged acquisition. The full route retains longer setup pauses and repeated fixed-camera chains. The runtime is 60 Hz and delivery is silent, normal-speed 1920×1080 H.264 at 30 FPS. Coverage includes:

- Separate sword pickups and inventory; X dual selection.
- Standing LMB right/left/right/left hit and whiff chains; MMB explicit left attack.
- Actual held CTRL deep-crouch R/L/R/L whiff chains, both stationary and walking with actual W input.
- RMB guard receiving actual training-rig contact; one-hand switching; shield swap; stow and redraw.
- The six original controller traversals: crouch, jump, slide, roll, vault and climb.

Hits and whiffs use unchanged swept runtime collision. Standing dual routes explicitly assert `Dual_Lane_A_Right`, `Dual_Lane_A_Left`, `Dual_Lane_B_Right` and `Dual_Lane_B_Left`. These are the separately authored dual A/B lanes; singlehand source clips remain unchanged. Dedicated crouch routes assert `Dual_Crouch_A_Right`, `Dual_Crouch_A_Left`, `Dual_Crouch_B_Right` and `Dual_Crouch_B_Left`, in that order. Additional checks require every crouch attack sample to be actually crouched, with locomotion present only in the walking test. Duplicate hits, finite transforms, special-state pose preservation, and final state are checked. Before ordinary combat and guard fixtures, bounded waits observe the real `is_dual_combat_ready()` accessor for at most 240 actual 60-Hz frames, failing on timeout. No readiness is written or fabricated. Initial X draw and equipment-redraw acquisition frames remain visible and sampled. Separate readiness tests exercise early input edges and guard gating; the movie does not pretend those tests occurred merely because ordinary combat passes.

Run after the runtime is frozen:

```sh
ARM_CAPTURE_DISPLAY=166 tools/record_dual_sword_inputs.sh --out ../dual_swords_finish_20261106/capture_inputs
python tools/review_dual_sword_keyframes.py ../dual_swords_finish_20261106/capture_inputs
ARM_CAPTURE_DISPLAY=167 bash tools/record_dual_sword_multiview.sh --out ../dual_swords_finish_20261106/capture_multiview
ARM_CAPTURE_DISPLAY=168 bash tools/record_dual_sword_multiview.sh --out ../dual_swords_finish_20261106/capture_grip --closeup
```

Each output directory must be new. Runtime source hashes before and after and an empty stability diff establish an unchanged build during each capture. The encoded MP4 is fully decoded for error checks. Raw sampled poses, real input events, authority events, health/energy and assertions are in `input-frames.json`. A failed assertion exits 3 and is retained. `summary.json` contains measured results, not a blanket visual-quality claim.

`record_dual_sword_multiview.gd` is a separately labelled **animation fixture, not actual-input gameplay**. It runs the real skeleton modifiers at 30 FPS with nine equipped armor slots, all six gaits and complete four-cut chains at standing, crouch idle and crouch walk. Front, right-side and rear-oblique views are synchronized. The optional closeup follows each final hand pose only after that pose's deferred skeleton update, before rendering, with physics interpolation disabled. The JSON includes palm and both sword-tip frame margins. A centered hand anchor is not proof that every part of the palm is visible or clear: full continuous palm-mesh inspection is not claimed. Exact-pose witnesses and the independent triangle-geometry report cover those questions separately.

Very small grip-marker errors verify attachment consistency only. They do not prove natural movement or absence of actual skin, armor or sword mesh intersections. Use the separate triangle geometry witnesses and decoded video review. The old shared-hilt mode is not covered by this deliverable and is removed from runtime controls.
