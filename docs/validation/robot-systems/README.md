# Current robot multi-system demonstration

Status: source and headless preflight checkpoint only; graphical capture is in progress, not accepted complete.

`tools/render_robot_systems.gd` loads the unmodified actual `field_run.tscn`, current 65-bone mechanical appearance. Uses synthetic movement action holds, the original mission interaction path (advance_mission with ordinary reach/LOS/hold checks), and public weapon commands. Chapter setup teleports are explicitly outside recorded segments; this is not a continuous manual playthrough. No OS input. Preflight logs retain first too-far sword pickup failure; second preflight corrected only demo standing distance, without modifying gameplay.

Second headless preflight observed ground/slide, air/landing/roll, vault and mantle, supply, chest armor, rifle pickup/equip, four accepted shots, accepted reload, visible back-stow completion, sword pickup/equip/two hits, axe and spear attacks, shield equip/block, crate movement, two supply cases/cell/gate/extraction. `unequip()` returns false deliberately while starting asynchronous stow; do not treat its return alone as failure or completion. Graphical final capture additionally includes eight other armor slots, inventory, and pause menu; these additions are not yet verified here.

No flight/flyer/glider system exists in inspected movement controller: only GROUND, AIR, SLIDE, ROLL, TRAVERSE (vault/mantle). User's ambiguous flying wording is not implemented or simulated as a fake system. Ragdoll/sever, death, every UI branch, every device and infinite combat variants are not claimed fully covered. Historical firearm non-fixed-frame timing failures remain open as recorded in earlier evidence. Software/headless tests do not equal human acceptance.
