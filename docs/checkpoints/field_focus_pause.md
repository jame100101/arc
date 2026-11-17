# Field window focus-loss pause

Base: 275eb2b0b32aca5a7109fefa4923611238836b2b.

FieldControls now connects its own Window.focus_exited to the existing pause path. When gameplay loses focus it cancels the in-progress interaction, disables player/camera input, pauses the scene, and exposes the existing pause menu. An already-open inventory/settings menu is left intact. Regaining focus never resumes automatically; the player explicitly resumes. Existing menu interruption handlers cancel reload/attack transients. No controls, layout, assets, physics or animations were replaced.

Evidence: Godot 4.6.3 headless, synthetic Window signal, tests/test_field_focus_pause.gd. Before: 11 checks, 5 failures. After: 11 checks, zero failures, exit 0. Covers partial interaction, reload/ammo, pause UI state, explicit resume, held-interact release latch, prior disabled input, existing inventory and freed-scene callback. This is not actual OS focus-switch or rendered UI acceptance. No Mac operations were performed.

An earlier suspected rifle/inspection transition defect was disproved by 8 passing checks: cancel_combat already clears inspection. No unnecessary modification was made for that suspicion. A first diagnostic launch failed to open an old user log and crashed before testing; a new task-private runtime directory resolved the launch without deleting old logs.

Related unchanged regressions: restart interaction release 13/13, inventory drag close 10/10, rifle ownership/inventory 27/27; each exited 0. These validate synthetic/scripted behavior, not device or animation quality.

Independent review added lifecycle coverage: ignore focus signals after leaving the tree, and synchronize the existing pause state when the HUD's deferred binding completes. Final focus suite: 13/13, exit 0, including loss before HUD binding and removal before free. field_hud changes are limited to a detached-tree guard and initial menu-state synchronization; retain any separate map-objective extension when merging.
