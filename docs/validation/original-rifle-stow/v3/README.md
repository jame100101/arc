# V3 synchronized review candidate

Source checkpoint: a27de442b1f5505078368841409bb563a6c1f67c. No new third-party animation. Draft PR, not merged or user accepted.

## Changes since v1
- Strict four-angle sampling: freeze the final skeleton, not just stow time. Each of 91 timestamps has identical bone hash, weapon transform and action time in all 4 views. SYNC_FAILURES 0.
- Lower dominant elbow during the raise, removing shoulder/neck pinching.
- Release wrist follows a lower outside-rib curve. The freed palm returns relative to the solved forearm rather than forcing an idle world-space orientation onto a bent arm.

## Verified evidence
- 364 actual Godot rendered synchronized PNGs identified in pose-manifest.json. The diagnostic fixture freezes incoming idle pose for strict comparison, unlike live gameplay.
- Original field_run, synthetic F InputEvent through normal gameplay authority: 105 frames under --fixed-fps 60: 77 active samples with time advancing exactly 1/60 second per frame, followed by 28 stable back frames; ends equipped=false, back=true, visible=true. Video is actual engine rendering, not concept imagery.
- Current-source headless regression: firearm 40/40, action 18/18, inventory 30/30. 88 total assertions, 0 failures. Logs included.
- Numerical grip <0.000001m, zero reach clamp; start translation <0.000476m and rotation 0 for both hip and ADS fixtures.
- Godot 4.6.3 Compatibility / Mesa llvmpipe software rendering. Not hardware-GPU performance, real OS input or controller acceptance.

## Review boundary
Independent v3 pose review verifies all 365 pose/sample hashes and four-angle synchronization. The previously severe f66 elbow/forearm fold and wrist twist are visibly resolved; a folded gripping arm before docking remains intentional. Independent review of the corrected fixed-timestep live video accepts this as a limited cloud-rendered synthetic-input action check: raise, cross shoulder, dock and release remain visible and continuous. Finger grip detail and visible back fastening remain limitations, not final art sign-off. Whole-mesh collision freedom across arbitrary equipment, movement and camera angles is not claimed. Torso-bound rifle and support webbing exist; detailed visible sling fastening remains a presentation limitation. User/device acceptance remains separate.

## Capture correction
The earlier un-fixed gameplay render advanced 0.13333 seconds per captured frame on software rendering; that video is rejected as timing evidence. The included `*-fixed.mp4` was recaptured with --fixed-fps 60, not merely re-encoded. Capture tooling now asserts 75–79 active frames and 1/60-second increments so the mistake fails explicitly.
