# Follow-up evaluation: keep accepted v3 motion

No new production change accepted in this follow-up. Source was restored byte-exact to commit 366baf10488d7d394463e1cc1db00c2faffdcc95: firearm_pose_modifier.gd git blob d046e3904e5b6d980007b2c9c28be4ce9c7c5878.

## Back mount candidate: rejected
Two fixed retention rings and revised support endpoints were tested with 28 actual Godot software-rendered views (7 timestamps x4) and 18 action-state assertions. Despite numerical/state passes, independent visual comparison rejected the upper green rectangular protrusion near the back of the head. It did not clarify a plausible shoulder attachment or improve the side gap. No candidate source merged or retained as production.

## Finger grip: retain current pose
Independent close-up software rendering inspected four times f0/30/42/54 at four angles (16 PNGs). Middle/ring/little fingers and thumb wrap the grip; the index remains safely indexed along the receiver, not on the trigger. The right hand relative to the rifle is essentially invariant across those times (matrix maximum difference <9e-7, position <3.6e-7m). Thus the locally visible receiver-pin/hand-back overlap exists already at the initial hold, rather than being introduced by the stow action.

An isolated test inset all six ReceiverPin nodes from x +/-0.037 to +/-0.032m. Rendered comparison still showed the pin-like spots at the hand silhouette: rejected, not a fix. No production firearm detail, grip marker, hand skeleton or finger posture was changed. Sparse cylinder-axis/skin-triangle sampling found no crossing but cannot prove exhaustive mesh separation.

## Remaining boundary
V3's limited synchronized-pose and synthetic-input action acceptance remains valid. Detailed sling/harness fastening and exact hand/receiver surface contact remain art/mesh-fitting work. Do not claim these candidates improved them or claim all-view collision freedom. The comparison image records rejected options so future work does not repeat them.
