# Retire unnatural dual-sword combat and retain original actions

The user reviewed the dual-sword film and rejected its motion quality. This change follows their explicit fallback: remove dual wield if a convincing redesign cannot be obtained. It does not present the earlier wrist/collision polish as a natural-motion fix.

## Decision

The prior runtime drove the swords along separate shoulder-relative lanes, then fitted the arms to those lanes, while applying a separately weakened one-handed torso source. That can satisfy grip and clearance checks without preserving a believable full-body action.

The existing original KayKit CC0 source contains three actual authored dual-wield clips: `Melee_Dualwield_Attack_Chop` (1.267 s), `Slice` (1.167 s), and `Stab` (1.600 s). They were evaluated in a separate project with raw full-body playback, target arm-axis alignment, and an additional hand-bound-sword/pelvis-motion diagnostic. They were not integrated into the game. Native rendered comparisons still show unsuitable wide-elbow/arm postures on the realistic UBC proportions. The supplied three attacks also do not provide a matching dual guard, carrying locomotion, or complete transitions. These are stylized authored assets, not verified human motion capture. The experimental retargets are excluded from this release.

Human-practice source text supports coordinated body action and complementary weapon roles. Human video links were found, but the research did not successfully inspect their footage; no claim of mocap extraction, measured human timing, or historical accuracy is made.

## Product changes

- Remove the second sword from the live catalog, pickup list, inventory presentation and controls.
- Remove X/5/middle-mouse dual bindings. Reject obsolete dual equip and pose requests.
- Retain sword, axe, spear and shield. Do not restore the earlier shared-hilt two-hand mode.
- Preserve original player controller, animator, body modifier, roll authoring and animation resources. No movement clip is replaced.
- Retain a separate approximately 5 mm rear armor-rim inset, reducing a demonstrated slide rim contact without changing any bone motion.

Old dual implementation/test/report files remain as historical source; they are not current enabled gameplay or current passing acceptance claims. The new negative-equipment test explicitly checks this boundary.

## Validation scope

Validation accompanies the selected source identity. It includes a 20-check real-scene removal/equipment test, retained original controller and one-handed tests, and an exact 714-pose × 65-bone single-handed preservation comparison. A newly recorded normal-speed native gameplay film uses scripted input, not a human player. Starting teleports, full armor and gameplay-camera yaw resets are disclosed. It shows normal pickup, single-sword attacks, unequip, walking/running/crouching, a full seated slide, roll and climb. No animation seeks or injected damage drive those demonstrations.

This is a feature removal with preserved original movement, not a claim that every original animation/contact is perfect. Existing inherited climb hand/neck behavior was not rewritten. The silent film does not imply sound implementation.

## Sources

- KayKit author / CC0 and retargeting caveat: https://kaylousberg.itch.io/kaykit-character-animations
- KayKit contents: https://kaylousberg.com/game-assets/character-animations
- Quaternius alternative CC0 libraries: https://quaternius.itch.io/universal-animation-library-2
- Practitioner paired-swords handout: https://sword.school/wp-content/uploads/2015/06/Twos-Company-PartIV.pdf
- Practitioner hip/step discussion: https://www.hyohonitenichiryu.it/ryu/articoli/koshi-waza/
- Human-video reference candidate, not successfully watched: https://www.youtube.com/watch?v=SOBWoI7gkvY

Reference footage and practitioner documents are linked only and are not redistributed game assets.
