# Retained original movement after dual-wield removal

This selected removal version removes live dual-sword selection, pickup, hotkeys, attacks and inventory/HUD presentation. Removal was selected after native asset comparisons did not show a sufficiently natural replacement.

Retained equipment: sword, axe, spear and shield. Original singlehand combat, controller movement, slide, full roll, climb/vault and push support code remain in place. X, 5 and middle mouse no longer select/attack with a second sword. Obsolete direct dual requests are rejected. The previously retired two-hands-on-one-hilt mode is not restored.

The original player_controller.gd, character_animator.gd, roll_authoring.gd, melee_body_modifier.gd and base animation resources are untouched. Do not delete twohand_fullbody.res: the original spear path still uses it. The new experimental KayKit dual resource/importer/preview and superseded wrist-finish regression are excluded.

The existing approximately 5 mm armor-rim geometry correction remains a separate visual change; it does not change original bone movement. Old dual-specific helper code, tests, recording tools and documents are retained only as history and are not passing/current product features. The new retained-equipment test explicitly rejects dual actions. The retained verification suite runs original singlehand and controller tests without lowering their expectations; original singlehand preservation is checked against the original external baseline.

Validation results are summarized in verification/RETAINED_MOVEMENT_VERIFICATION.md. A gameplay film is supplementary evidence, not a substitute for original-motion equality and real-input checks. Functional passes alone do not establish naturalness.
