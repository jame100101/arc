# Existing field camera preferences survive scene/process restart

Base: 50700d3bd2140289d49065c24fd58e375e1bcce8.

Scope: the existing sensitivity slider and invert-Y checkbox only. No new UI, keybinding, map, model, animation or gameplay-save behavior. A source search found no prior ConfigFile/user:// save contract. Preferences live in a separate user://arc_camera_preferences.cfg. Original defaults remain when keys are missing/invalid. Existing numeric bounds remain 0.0005..0.005; non-finite inputs are ignored.

Saving loads the existing preference file to preserve unrelated sections/keys, refuses to replace malformed/unreadable files, and writes a uniquely named temporary file before rename. Current camera settings still apply if storage fails; a warning is emitted once per controls instance. This is not a multi-process settings synchronization system. No existing player data was accessed or modified during validation; all runs used a new task-specific HOME/XDG runtime.

Godot 4.6.3 headless verification:
- Before: current camera applied both choices, but scene recreation lost sensitivity and invert-Y (2 failures).
- After: four assertions passed, including actual camera and existing pause control values after recreating the full field scene.
- A separate process without invoking setters read the persisted choices: pass, exit 0.
- Preference storage tests: 12/12, including missing file, bounds/type checks, NaN refusal, unrelated-section preservation, malformed-file byte preservation and failure return for absent destination. Two expected ConfigFile parse error messages were produced by the deliberately corrupt fixture; not reported as a zero-error run.
- Focus pause 13/13 and restart interaction release 13/13 passed after the change.

These are scripted state/storage tests, not a new visual redesign or physical keyboard/controller acceptance. The static hand/animation limitations remain unchanged.
