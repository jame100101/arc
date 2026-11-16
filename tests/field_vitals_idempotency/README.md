# FieldVitals death idempotency regression

Run `python3 tests/field_vitals_idempotency/run.py` from the repository. Set GODOT_BIN if needed. Python 3 and Godot 4.6.3 required. Test sources use .gd.txt so their PlayerController double cannot pollute the actual game's class registry.

The runner copies the current repository FieldVitals into a temporary isolated project. PlayerController and Mission are explicit minimal doubles. No movement, rendering, actual player input, full-game integration or device acceptance is claimed.

19 assertions cover live positive/zero/negative damage, preserved living stats/gate synchronization, lethal clamping, one death notification and mission cancellation, repeated dead damage, real reset_for_run, and landing signal death followed by combat damage. Original blob 2fc3684849e2ff97b88ef3660d3c210841bad3b4 yielded 7 failures; guarded candidate yields 0.

This is API-level defensive hardening: the known melee receive_attack caller already guards dead actors. It is not proof of a normal-player-path defect. Only health <= 0 is newly guarded; living zero/negative damage retains old behavior. No animation, armor, physics, UI or null-player behavior is changed.
