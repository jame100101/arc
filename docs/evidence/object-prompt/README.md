# Object-local pickup prompt readability

Godot 4.6.3, native forest, Mesa llvmpipe software rendering, synthetic action input. No human or hardware/controller acceptance claimed.

Only field_hud drawing changed: text-measured translucent dark backing and hold progress directly below the target prompt. Existing extraction overlay remains separate; navigation bounds, behind-camera early return, inventory, minimap/status and interaction state logic are unchanged.

## Evidence
- forest-result.json: actual walking, supply hold, release cancellation (zero progress / zero cargo), retry and one committed pickup, stamina recovery. No errors.
- geometry.log: 11 checks, fitting plus minimap/status/viewport bounds at edge positions.
- inventory.log: existing rifle-inventory regression 30 checks, zero failures.
- matched-run.log: final native render run, no script errors.
- Native 1280x720 before/after captured in the same paused scene with identical recorded state, camera projection and minimap pixel hash. Only the HUD draw callback was swapped for the baseline from df6b5a3; simulation resumed for cancel/complete. No image compositing.
- 640x480 actual narrow capture reviewed; prompt stays inside frame without overlapping status.
- Initial isolated comparison callback lacked a SceneTree viewport and failed; discarded. Final comparison attaches baseline HUD before copying state and rendering. This was a test-fixture error, not production runtime.

Reproduction: tools/check_forest_object_prompt.gd (actual forest route, render-capable instance; output user://object-prompt). tools/check_object_prompt.gd runs headless bounds checks. The two matched PNGs are delivered separately; screenshot hashes retained here. Visual brightness/real hardware performance remains outside this checkpoint.
