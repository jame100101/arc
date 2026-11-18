# Current robot multi-system demonstration

## Recorded result

29 segments, 1404 actual Godot frames at 20 fps, 70.2 seconds, 960x640, no audio capture. Godot 4.6.3 Compatibility / Mesa llvmpipe software rendering. Source at checkpoint 5894711d75b1fbd7fa22ccd794f47bcf51642ad5. Complete MP4 decode passed. All 26 recorded-state checks in recorded-summary.json were observed, **not 26 full acceptance tests**.

The script loads unmodified field_run.tscn with current mechanical appearance. Movement uses synthetic action holds. Interaction uses original advance_mission reach/LOS/hold path; weapon operations use public gameplay calls. Chapter positioning teleports are excluded from capture; this is not continuous manual play, physical keyboard/controller input, or hardware GPU acceptance. Video chapter wording WALK is a generic movement label: the initial motion is ordinary jog, not a tested slow-walk toggle.

## Preserved problem and limits

The initial multi-system video intentionally retains a discovered back-rifle error: during low weapon-pickup crouch, gun floats above descending torso. Independent adjacent-frame review f0480/f0485/f0495 confirms it. Numeric reproduction before fix: maximum final chest attachment error 0.832326 m and 1.221731 radians. This is not hidden or relabeled as successful integrated acceptance. A subsequent minimal final-pose attachment correction and separate local capture are recorded below when complete.

Shooting segment fires four accepted shots and reloads 20 to24, reserve92; crosshair is right of target and target health stays600. It proves firing/reload, NOT bullet impact acceptance. Sword segment has two real swept hits, target600 to505 at sampled first hit. Nine armor slots are demonstrated across separate segments; chest is deliberately dropped afterward so mechanical body remains visible, not all nine worn simultaneously. A shield blocking posture is shown, not a full hostile shield-contact test. Main-hand axe/spear attacks occur in clear space; no claims of respective target hits.

No flight/flyer/glider system exists in current controller: GROUND/AIR/SLIDE/ROLL/TRAVERSE (vault/mantle). Weapon inspection, opponent-training toggles, health death/ragdoll/sever, every UI branch, arbitrary framerate timing and every device are NOT exhaustively covered. Historical non-fixed-frame firearm failure remains documented. First preflight sword pickup failed from too far; second changed only demonstration standing distance, preserving gameplay reach. unequip returns false while starting asynchronous back-stow; recorded completion uses state, not return value alone.

## Chapters

- 00.00s: 01 / WALK - SPRINT - SLIDE (3.00s)
- 03.00s: 02 / JUMP - LAND - ROLL (2.50s)
- 05.50s: 03 / LOW WALL VAULT (2.00s)
- 07.50s: 04 / PLATFORM MANTLE (2.00s)
- 09.50s: 05 / SUPPLY CASE INTERACTION (2.00s)
- 11.50s: 06 / PICK UP AND EQUIP ARMOR (2.00s)
- 13.50s: 07 / RIFLE PICKUP - EQUIP (3.00s)
- 16.50s: 08 / AIM - FIRE - RELOAD (5.00s)
- 21.50s: 09 / ORIGINAL BACK STOW (1.75s)
- 23.25s: 10 / SWORD PICKUP - EQUIP (3.00s)
- 26.25s: 11 / SWORD CUTS - GUARD (3.25s)
- 29.50s: 12 / AXE PICKUP - EQUIP - ACTION (3.60s)
- 33.10s: 12 / SPEAR PICKUP - EQUIP - ACTION (3.60s)
- 36.70s: 12 / SHIELD PICKUP - EQUIP - ACTION (3.60s)
- 40.30s: 13 / PHYSICAL CRATE PUSH (2.50s)
- 42.80s: 14 / ARMOR SLOT - HELMET (1.75s)
- 44.55s: 14 / ARMOR SLOT - SHOULDER_L (1.75s)
- 46.30s: 14 / ARMOR SLOT - SHOULDER_R (1.75s)
- 48.05s: 14 / ARMOR SLOT - GLOVE_L (1.75s)
- 49.80s: 14 / ARMOR SLOT - GLOVE_R (1.75s)
- 51.55s: 14 / ARMOR SLOT - BELT (1.75s)
- 53.30s: 14 / ARMOR SLOT - LEGS (1.75s)
- 55.05s: 14 / ARMOR SLOT - BOOTS (1.75s)
- 56.80s: 15 / EQUIPMENT INVENTORY (1.50s)
- 58.30s: 14 / SECOND SUPPLY CASE (1.75s)
- 60.05s: 15 / RECOVER POWER CELL (1.75s)
- 61.80s: 16 / INSTALL CELL - OPEN GATE (3.20s)
- 65.00s: 17 / EXTRACTION TIMER (4.20s)
- 69.20s: 18 / PAUSE MENU (1.00s)

## Discovered attachment issue: minimal correction

After preserving the full original video, FirearmPose now connects one skeleton_updated callback. Only passive back_stowed, not equipped, not actively stowing equipment is reattached against final spine_03; harness follows the same final pose. It does not write bones, reorder modifiers, change pickup reach, dock transforms, physics or weapon logic.

A dedicated 180-sample original-scene test measures against animator final-pose snapshot during actual sword pickup: before max positional error0.832326m, after0m; direct maximum basis-column difference0 after fix. Sword acquisition and back-stowed state both true. Initial after-render check used Quaternion.angle_to and returned0.001196rad even with identical basis matrices, incorrectly failing the0.001 threshold; its raw log is retained. Checker now compares basis columns directly, rather than loosening the angle threshold. Final basis check passes. Separate 90 rendered frames/3 seconds at30fps show the fixed pickup; these are not substituted into the original70.2s evidence.

Post-fix stow18/18, inventory30/30, firearm40/40, mechanical harness8/8 regressions pass (96 assertions). New attachment check is separate. Software rendering only, no exhaustive every-pose collision or human acceptance claim.
