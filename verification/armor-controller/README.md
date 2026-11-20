# Armor hint and controller focus

Base b971f34960afef19e4e009a96f0cdd9bc16cfed0. Blocked armor pickups no longer imply G drops the nearby target. Keyboard/mouse use Tab; controller uses Back. Equal durability wording is accurate. G still drops the separately selected armor slot.

Inventory controller open/reopen focuses the selected armor slot only on menu rebuild, not on draw. Full original scenes/field_run.tscn, original 65-bone human and fitted trousers, actual field controls, HUD, inventory and armor system: Godot 4.6.3 headless synthetic event test 19 PASS, no warnings/errors. Fixture seeds actual helmet/boots equipment through equip_from (not a world-pickup test), then Back, D-pad and A select helmet, close/reopen, navigate to Drop and remove helmet while preserving boots. Tab, G, mouse click and B close also checked. Test script and log included.

An earlier candidate incorrectly refocused during _paint; actual integration exposed it and this commit removes that behavior. Previous isolated checks did not exercise the full paint path. Failure evidence remains in cloud audit, not presented as passed.

No physical controller, GPU/pixel or forest acceptance claimed. Restoration matched repository Git blob hashes; currently missing robot GLB, forest groundcover_layout.dat and forest menu image prevent full forest/robot verification. Existing pure source visual contracts preserved. No input mapping, layout, gameplay or camera changes.
