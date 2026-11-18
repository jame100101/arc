# Humanoid endoskeleton candidate

The box-shell appearance was rejected. The current original candidate instead has faceted cranial plates, recessed small optics, separate jaw/cheek structures, flat curved ribs and sternum, segmented spine, pelvic castings, paired limb shafts and complete five-finger chains. 50 rigid mesh groups follow the unchanged 65-bone skeleton. This is a work-in-progress humanoid mechanical character, not final art acceptance or a film-accurate T-800 model.

## Verified
- Godot 4.6.3 Compatibility, Mesa llvmpipe software rendering. 28 synchronized diagnostic images across 7 stow times x 4 angles; 0 skeleton synchronization failures.
- Actual field_run scene with synthetic F: 105 frames recorded at fixed 60 fps, 77 active action frames, zero timing errors; rifle ends visible on back and hands release. 1.75-second video, not a general gameplay demonstration.
- Fixed-60-fps headless regressions: stow 18/18, inventory 30/30, firearm 40/40. 88 assertions, no script errors in final test logs. New geometry check: 65 original bones / 50 mesh parts / 3 hidden source skins / finite transforms.
- Import generated the runtime GLB successfully; headless editor exit logged an editor-settings empty-path save error in its isolated temporary configuration. This is not hidden as a clean full-editor acceptance. Runtime and test logs are separately included.

## Limits
No hardware GPU, real input/device or full-action/movement acceptance. Existing human mesh grip/clearance metrics do not certify hard-shell surface collision. Shoulder/back straps are inherited; full fastening design remains open. Limb actuators are rigid decorative pairs rather than simulated telescoping mechanisms. Detailed hands, arbitrary equipment, crouch/run/roll and other action transitions need further visual review. The earlier non-fixed-frame firearm timing failure remains documented in robot-shell evidence and is not declared solved by an appearance change. Main remains unmerged.

## Independent visual review
Read-only review accepted the humanoid endoskeleton direction as a candidate. Selected four-angle poses and actual-scene frames f035/f065/f104 show no visible human skin or obvious major new limb separation. Inherited green sling/belt are too wide for the open skeleton and side ends appear suspended; specular highlights are bright. These remain known defects, not final visual sign-off.
