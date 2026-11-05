# Field camera and controls

Field-only configuration lives in `scripts/game/field_controls.gd`; it enables `CameraRig.field_camera_enabled` at runtime. The original `scenes/main.tscn` retains the legacy defaults. No assets or animation behavior are replaced.

## Integration

Add a Node with `res://scripts/game/field_controls.gd` under the field root, after Player. Default paths are `../Player` and `../Player/CameraRig`. It registers the `field_controls` group. The HUD owns ESC/Tab presentation and calls `set_menu_open(bool)`; controls own actual SceneTree pause, character/camera input gating, mouse capture, and Q shoulder switching. HUD must use `PROCESS_MODE_ALWAYS`.

- `menu_changed(open: bool)` and `settings_changed` signals
- `set_menu_open(bool)`; restores the character's previous enabled state
- `get_settings()` returns sensitivity, inverted Y, and deadzones
- `set_mouse_sensitivity(value)` accepts 0.0005–0.005 radians/pixel (default 0.0022)
- `set_invert_y(bool)`
- Runtime action `field_menu`: Escape / controller Start. HUD should consume this action.

## Framing and movement

Field framing: 2.8 m boom, 0.58 m signed shoulder offset, 1.48 m standing pivot, 70° normal FOV. Hold right mouse / LT to observe at 58° FOV and 0.86 boom scale; there is no shooting mechanic. Focus blends smoothly and reduces look sensitivity. Q / right-stick click switches shoulders through a collision-tested interpolation. Sprint FOV and landing dip are restrained; no bob or extra shake is added.

Runtime gamepad bindings: left stick movement (0.20 radial deadzone), right stick view (0.18 deadzone plus quadratic response), A jump, B roll, X interact, Y crouch toggle, left-stick click sprint, right-stick click shoulder switch, LT focus, Start menu. Existing keyboard/mouse mappings are retained. Runtime mapping does not modify `project.godot`.

Paused input is gated for both mouse and gamepad. Jump/roll/crouch buffers are cleared and button edges synchronized when closing menus, preventing a menu press from replaying as a jump. Input state disabled by a mission is preserved across pause/resume.

## Verification

Engine actually available: Godot 4.6.3 stable (not 4.7). Run with writable HOME/XDG directories.

At **30, 60 and 120 Hz**, `tests/field_camera_regressions.gd` passes **12/12 each**:
- Real sphere overlap checks at both shoulder walls and throughout a narrow-corridor shoulder transition
- Dynamic prop on collision layer 2 blocks camera
- Focus reaches 58° / 2.408 m and releases to 70°
- Menu blocks mouse and right stick, resumes stick look, does not replay a menu jump
- Right-stick drift rejection and left-stick deadzone configuration
- Low tunnel roof clearance immediately on posture transition

Existing `camera_clearance_regressions.gd`: **3/3 each** at all three rates. Existing `test_camera_motion.gd`: **3/3 each** at all three rates. No regressions to prop protection, low-roof protection, stair follow continuity or reset momentum.

Machine-readable new results: `artifacts/verification/field_camera_{30,60,120}.json`.

Limitations: these are headless physics/input regression tests; a physical gamepad was not attached. Parent visual recording covers framing and HUD integration separately.
