# Loading-only controller cancel
Base draft: fc9c75281e8fcd182a18900361470368a036c549.

Reproduced before fix: ui_cancel had Escape only; B/Back did not cancel. Keyboard Escape and focused Cancel+Enter already worked. Fix: receive unhandled input instead of key-only input, and accept a pressed Godot JOY_BUTTON_B as a local fallback only while loading. No InputMap, controller/gameplay code, or project.godot changes. Outside loading returns immediately; Back and release events retain prior behavior.

Run Godot 4.6.3 headless --fixed-fps 60 --script tools/check_loading_cancel.gd. All three paths (Escape, B, focused Cancel+Enter) restore map/character selection, summary, enabled buttons, Start focus, hide progress/cancel, and relaunch actual training scenes. Menu InputMap unchanged; outside-loading Escape/B and B release/Back negative checks pass. Existing Tab/Enter/right-arrow UI regression also passes.

To make cached loading cancellable deterministically, the test temporarily disables ONLY menu loader polling while actual background loading and normal UI input remain active. No simulated successful scene entry. Real bounded waiting verifies relaunch. This is synthetic cloud input, not physical-pad or hardware-render acceptance.

Initial checker compared InputMap before any game launch and after three launches, incorrectly flagging pre-existing gameplay action registration (field_controls/melee/field_run). Initial result is retained; corrected check compares full bindings immediately before/after each menu cancel, excluding the legitimate game initialization boundary. No production binding changes were made to satisfy this check.
