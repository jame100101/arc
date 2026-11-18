# Current robot + Pine Forest integration checkpoint

Base draft: 46539740873c33f008451e7526f4d3688659f885. Restored only map assets/scripts/scene from approved CC0 checkpoint archive. Original source https://polyhaven.com/collections/pine_forest and https://polyhaven.com/license . Website example renders are not included.

Archive 91988071 bytes SHA256 ce9da6ab6aa4981d07268ea1499850315ee3442f12877a45c71db12f1397b308; all 117 manifest files plus ZIP CRC verified. Map is a new test stage, not recovery of a lost original project.

Current scene: 3207 original pine/fir instances with near/far meshes and terrain/trunk collisions, 169144 original groundcover placements, static original river mesh. The source rock library is not yet integrated. Groundcover data reproducible with tools/build_forest_groundcover.py and tools/pack_forest_groundcover.gd.

Gameplay: current robot and all original authorities retained. E pickup supports rifle, melee weapons, armor and mission supplies; two supply crates and battery, console power and extraction form a short creek route. Training map preserved. Forest training toggle guarded for absent target. Armor display rows spaced to reduce ambiguous interactions; original reach/LOS/nearest rules unchanged.

Evidence: current headless original-controller route uses no teleports and passes supplies, battery, power, extraction cancellation/re-entry, pause/resume and restart. Isolated equipment test uses fixture teleports, passes rifle/sword/chest armor, not route acceptance. Earlier armor approach selected nearer glove then spear; failures retained, corrected approach used rather than expanding reach or forcing priority.

Failure test deliberately detaches scene then uses invalid terrain placement. Exposes visible failure UI and returns to menu. First test found robot skeleton callback accessing detached node global transform; lifecycle guards fixed this, final log clean. Test prints failure_layer false after the original layer has been freed; earlier assertion verifies layer existed before recovery. Missing/corrupt asset packs are not covered.

Three actual 960x640 software-rendered views inspected for current robot/forest entry. No hardware GPU FPS or human play acceptance. Static water, incomplete rocks and current synthetic loot props remain. At this checkpoint menu was disabled; see subsequent test-entry enablement below. No release, no main merge.

## Review follow-up
Added final-skeleton callback tree guards for back-stowed rifle as well as robot shell. New test performs original E pickup, equips/stows, detaches the actual scene, injects a late skeleton-updated signal, frees it and opens menu: no errors, failures empty. This is bounded lifecycle regression, not exhaustive concurrency coverage. Forest duplicate/full-backpack rifle refusal now uses the same feedback line as training. Original fixed-60 regressions: 18 stow +30 inventory +40 firearm +8 harness =96 PASS, logs retained.

## Test-entry enablement and continuous demo
After recording finished, enabled map catalog entry labeled 松林溪谷 · 测试版, with visible map-detail/performance validation disclaimer. Actual headless menu UI-method regression passed threaded forest load, ready, pause/return, canceled load without navigation, training load with two retained targets, and return. Actual 960x600 software-rendered menu checked: title, disclaimer and start button readable. Training remains default.

Continuous video is 218 rendered frames at 12fps, 18.1667s, 640x360, no audio. It uses actual original character controller and synthetic E input, no route teleports: supply A -> battery -> supply B -> console power -> extraction success. Result failures empty; final MP4 full decode passed and decoded 6-image contact sheet inspected. Rendering is llvmpipe offline, not human input or GPU frame-rate acceptance. Overlay slightly overlaps top-left HUD in early segments; footage has not been represented as polished gameplay trailer.

Remaining: full-map boundaries/rocks, final interactive prop art, water motion, wider combat/traversal coverage in forest, hardware performance, and user playtest. This is a limited creek mission test stage, not full game completion. No export preset/package validation performed.
