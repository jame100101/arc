> Historical v1 evidence; its live gameplay video is rejected for capture-clock mismatch (see v3 correction). Current synchronized candidate and tests: [v3](v3/README.md). Do not use these older videos to assess current source.

# Original over-shoulder rifle stow

Authored for ARC, 2026-11-18. No newly sourced third-party animation.

## Behaviour
- F or a rifle unequip request starts a 1.30-second visible action.
- The support hand releases first. The dominant hand lifts the rigid rifle up,
  clears the right shoulder, rotates the magazine away from the torso and docks
  it on the back before releasing. The rifle is not hidden during stowing.
- Existing torso, arm and finger layers return smoothly. No arm bone translations
  or scale changes are introduced. Torso-bound webbing provides visible support.
- F repetition, firing, reload and competing equipment changes are blocked during
  the action. Menu/disabled input pauses it. Death/mission reset and traversal
  retain their cancellation authority.
- Inventory transfer occurs only after the visible action. Sword switching and
  valid inventory moves wait for docking; a full bag refuses stow without loss.

## Evidence and limits
Godot 4.6.3, Compatibility renderer, Mesa llvmpipe software GL. The videos are
actual Godot rendering, not a concept render; they are **not** hardware-GPU FPS,
OS-level keyboard testing, or human controller/device acceptance.

- Isolated pose: 91 time samples at 1/60-second spacing, each rendered at four
  angles (364 PNGs). Frame contact sheets checked throughout, important wrist,
  shoulder and release frames also enlarged by an independent reviewer.
- Active grip numerical maximum < 0.000001 m; no dominant-arm reach clamp.
  Original arm bone lengths are retained. Before-release grip is the measured
  contact contract; released hands intentionally leave the rifle.
- First-frame weapon translation difference 0.000476 m, rotation difference 0
  in the stationary numeric fixture; small idle motion is not frozen.
- Original field_run scene: actual F InputEvent through normal action handling,
  105 rendered frames. 77 frames in stow, 28 stable back-mounted frames after.
  Final state: equipped=false, back_stowed=true, visible=true.
- Final frozen-source tests: firearm regression 40/40, original stow state
  tests 18/18, inventory integration 30/30 (88 total, no failures).
- ADS start was also sampled: <0.000476 m initial translation change, zero
  rotation discontinuity, active grip <0.000001 m, no reach clamp.
- Original fixed-step baseline firearm suite: 40/40. The new feature's suite
  waits for visible stow rather than asserting instantaneous disappearance.
  No shooting/ammunition assertion is relaxed.

Residuals: forearm return can still feel slightly mechanical; front webbing is
partly occluded by the base mannequin. Fitted to this existing mannequin and
rifle, not proof for other skins, armor combinations, or every traversal pose.
User aesthetic acceptance and physical-device playtesting remain separate.

## Reproduce
Run from the project with Godot 4.6.3 and UAL_EXTRAS=0:

```
godot --headless --fixed-fps 60 --path . --script tests/test_original_rifle_stow.gd
godot --headless --fixed-fps 60 --path . --script tests/test_firearm_system_current.gd
godot --headless --fixed-fps 60 --path . --script tests/test_rifle_inventory.gd
godot --headless --fixed-fps 60 --path . --script tools/check_original_rifle_stow.gd
godot --rendering-method gl_compatibility --path . --script tools/render_original_rifle_stow.gd
godot --rendering-method gl_compatibility --fixed-fps 60 --path . --script tools/render_original_rifle_stow_gameplay.gd
```

Render helpers write reproducible PNGs beneath `.audit/`. The gameplay helper
uses the registered rifle pickup as a setup fixture; it does not claim a manual
walk-to-pickup playthrough. The test scene is unchanged.
