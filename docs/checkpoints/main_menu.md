# Main menu checkpoint

- Original training scene remains `res://scenes/field_run.tscn`; project entry is now `res://scenes/front_menu.tscn`.
- Native map catalog deliberately disables `res://scenes/maps/pine_forest.tscn`. A file appearing on disk is not acceptance: enable it only after the map scene, gameplay contract and return route have been tested.
- Actual threaded resource progress; cancel discards intent, consumes completed requests, and never enters an old request automatically. Retry may reuse an in-flight request for the same resource.
- Pause menu retains resume/redeploy/settings and adds return to main menu. Returning creates a fresh mission on the next start. Unavailable return scene leaves a visible error in the paused scene.
- Animator skips final-pose snapshots only while nodes leave the scene tree; normal animation, physical model and hand poses are not changed.

## Evidence and limits

Godot 4.6.3 fixed-step headless menu test: 19 assertions (default map, disabled map, four viewport bounds, missing resource, repeated start, cancellation completion, retry, mission nodes, pause return, visible error, fresh reentry). Native window observed in cloud software renderer: menu, start into training, Esc pause, keyboard selection and activation of return, actual menu restored. This is not hardware GPU/gamepad or exact remote-font visual acceptance: cloud uses diagnostic font copies; no fonts are included in this change.

Initial frame-count load wait was too short in wall-clock time; preserved failure and replaced with a 30-second wall-clock bound. Actual scene exit exposed an out-of-tree animator callback, corrected with lifecycle guards. Initial failure toast was hidden under pause; changed to a visible Control and tested. An intermediate test omitted its design-position metadata; corrected. An intermittent ObjectDB exit warning remains unclassified (observed in a normal test, absent in subsequent verbose run); do not claim exhaustive leak-free acceptance.

Original interaction test used a fixed pointer location for resume. Buttons move upward to fit the new third action; test now uses the real button rectangle center, with unchanged hover/pressed assertions. No new art, downloaded assets, weapon animations, Pine Forest geometry or third-party preview textures are included.

Regression results: inventory 24/24, identity drag 15/15, close-own-drag 10/10, restart-release 13/13. Interaction pointer update initially double-scaled because helpers accept design coordinates; corrected by converting the actual global button center back to design coordinates before those unchanged helpers. Original two failed runs remain evidence, not erased.
