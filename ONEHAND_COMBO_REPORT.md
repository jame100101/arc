# Single-hand linked attacks

## Behavior

- Single-hand sword and axe accept one buffered follow-up press during windup, active attack or recovery. Holding the button does not auto-fire.
- A physical press/release wholly between physics ticks is retained once. The event latch and polled held input cannot count one press twice.
- The buffer holds at most one request for 1.0 second of the contact-aware animation clock. Additional presses while full do not stack or refresh it.
- Recovery at normalized progress 0.18 can link directly to the next windup. No idle frame is inserted and no active damage window is skipped.
- Each actual stroke pays its original full stamina cost, receives a new attack ID and can hit a target only once. A buffered request pays nothing until consumed; stamina and action authority are checked again then.
- Cancel, menu, traversal, pushing, interaction, death, weapon changes and reset clear pending input. World contact discards the queue and cannot buffer another cut during that interrupted recovery.
- Sword/axe two-hand and spear remain single-swing actions. Existing first-strike damage, cost, phase durations and source sampling are unchanged. No audio or global hitstop is added; whiffs have no contact response.

## Motion

The two strokes alternate A/B/A, rather than merely changing a state number:

| Stroke | CC0 source | Windup source time | Active source time | Recovery source time |
| --- | --- | --- | --- | --- |
| A | Sword_Attack | 0.00–0.30 s | 0.30–0.63 s | Original smoothed 0.63–0.74 s |
| B | Sword_Regular_B | 0.00–0.15 s | 0.15–0.37 s | 0.37–0.533333 s |

B is the existing retargeted 64-track clip in melee_cc0.res, not a newly downloaded asset. Actual sampling shows a reverse lateral cut compared with A. The body and arms use the same deterministic source/time helper and the same 19-sample rotation filter.

The new windup blends from the preceding stroke's actual weighted recovery pose. A single smooth bridge finishes at 90% windup; the redundant carry fade is bypassed while chaining. The body separately preserves its actual local pose delta before blending to the same source. First, unchained swings retain their original path.

B requires about -10° local shaft roll rather than A's existing +47°. Final runtime measurements show positive, speed-weighted cutting-edge alignment of 0.992 for sword B and 0.994 for axe B, so the cutting edge leads instead of the broad face.

## Verification

- test_melee_combo.gd: **109 passed, 0 failed**. Includes real A/B/A target hits, unique hit IDs, exact damage/cost, rapid and held inputs, same-tick clicks, cancellation/menu/death/reset, wall blocking, 30/60/120 Hz local-clock fixtures and unchanged two-hand/spear behavior.
- test_melee_system.gd: **80 passed, 0 failed**. Only the intentionally changed single-hand buffer assertion and its completion wait were updated. Original collision, damage, stamina, guard and inventory checks remain.
- test_melee_no_audio.gd: **75 passed, 0 failed**, zero audio nodes.
- test_melee_impact_clock.gd: **53 passed, 0 failed**.

At 60 Hz, final A/B/A runtime samples show:

- Sword chain boundaries: hilt steps 3.44 cm / 1.82 cm; tip steps 8.15 cm / 4.12 cm.
- Axe chain boundaries: hilt steps 5.48 cm / 3.30 cm; tip steps 7.00 cm / 3.99 cm.
- Maximum chained-windup tip step: sword 34.84 cm; axe 21.00 cm. The earlier double-fade candidate reached 62.94 cm / 41.08 cm and was rejected.

Logs and machine-readable measurements are in artifacts/onehand_combo_qa/. The reproducible numerical probe is tools/probe_onehand_combo_motion.gd. Numerical tests use explicitly declared scene/input fixtures; they do not substitute for rendered, real-input video review or full mesh-intersection QA.
