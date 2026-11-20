# Default human checkpoint
Base: 8891d1ea5a50347646c199e7d2163d661efd6a8a.
Only runtime change: appearance_catalog.gd selected_id initial value ROBOT -> HUMAN.
Existing explicit robot selection, session persistence and debug overrides preserved.
No meshes, clothing, rig, gameplay, inventory, camera, controls, or other UI modified.

Godot 4.6.3 headless isolated transition audit: training-first-final.log and forest-first-final.log, separate fresh processes, 22 PASS each, zero warnings/errors. Full original front_menu.gd, map_catalog.gd and theme logic; synthetic button pressed signals; actual engine threaded load and scene transitions. Two map paths point to minimal receiver scenes recording the same Appearance.active_id used by original character_animator.gd. Checks cover no-selection first entry, return/reenter both maps, explicit robot selection and persistence, switching back to human, invalid id rejection.

LIMIT: Receiver scenes are NOT actual maps/character meshes; placeholder system fonts and blank atlas are NOT visual acceptance. Original animator source read confirms human branch calls human_outfit.setup with existing fitted trousers, not runtime tested here. No physical controller/GPU/full gameplay result claimed. Existing unrelated armor/focus candidates are not included.

Initial attempt failed because XDG data directories resolved to a nonwritable home; final runs use isolated /tmp XDG directories. Initial failure logs retained; not counted as game defect.
