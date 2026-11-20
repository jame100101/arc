# ARC robot appearance trial

Original rigid, segmented industrial robot shell on the existing UBC 65-bone rig. No external robot asset. `robot_shell.gd` creates 64 mesh components once, hides 3 original skinned meshes, and reads final skeleton transforms. Original meshes remain resident for established anatomical grip/clearance calibration; no rest bones, animations, controller or gameplay authorities changed. No collisions added. `ARC_HUMAN_APPEARANCE=1` restores the original appearance on startup.

## Evidence
- Godot 4.6.3 Compatibility, Mesa llvmpipe software rendering, NOT hardware GPU or human/device operation.
- 28 synchronized rendered views (7 action times x 4 angles): SYNC_FAILURES=0, grip maximum 0.000000334 m, no reach clamp. Overview shows selected actual rendered frames.
- Actual field_run scene: synthetic F, 105 captured frames at fixed 60 fps; 77 active action frames, 28 stable frames; 0 timing errors; ends equipped=false/back=true/visible=true. Video is 1.75 seconds, not a full gameplay demonstration.
- Final robot structural check: 65 original bones, 64 rigid pieces, 3 hidden source meshes, finite transforms.
- Stow 18/18 and inventory 30/30 regression assertions. Fixed-60-fps firearm regression 40/40.
- FIRST non-fixed-timestep firearm run was 35/40: shot acceptance, spending ammo, flash and two reload assertions failed. This log is retained, not replaced with the passing run. Tests use frame-count waits; final fixed timestep makes their 60 Hz timing assumption explicit. Do not claim a validated arbitrary-framerate regression from this result.

## Limits
This is a reversible appearance candidate, not final art approval. Head/chest are deliberately simple hard-surface shapes and limbs have exposed ball/hinge joints. Existing animation is retained, not physically constrained robotic joint simulation. Detailed shoulder strap/mount fitting remains open. Limited angles show no obvious new major penetration/disconnection, but arbitrary movement, equipment, close-up exact contacts and real user/device handling are unverified. Original skin-based clearance values are not a certificate for the new hard-shell geometry. No main merge or release.
