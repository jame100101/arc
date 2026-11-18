# Human appearance / fitted trousers
Derived from this project's Quaternius Universal Base Characters male (CC0):
https://quaternius.com/packs/universalbasecharacters.html
https://quaternius.com/faq.html
Original scene SHA256: 9a30f7508c93b8910814f2b3bbe8641872049b250bbf480ba8bbff29435b6605.
Official author license verified; original download ZIP provenance was not recovered in this audit.

Rebuild with Godot 4.6.3: `--headless --path . --script tools/build_human_trousers.gd`.
Original scene is unchanged. Derived upper body/feet and trousers retain original 4-weight skinning. Trousers are clipped at rest-space y=.12..1.04 with 4mm shell and boundary stitching. Covered body triangles are removed only from the derived instance to prevent skin poking through. Actual trouser bone palette contains pelvis/spines/thighs/calves/feet, no arms or fingers.

`appearance_catalog.gd` is a minimal session appearance choice, not a clothing simulation. Default remains endoskeleton. Front menu permits human/robot selection. Existing environment rollback is preserved. `human_outfit.gd` owns instance materials and attaches the prepared trousers to the original Skin/SkeletonPath. Future outfits can be registered without replacing movement, combat or animation controllers.

Checkpoint verification: headless weight/skin/material/catalog checks passed; eight actual software-render idle/crouch views inspected, no obvious exposed skin clipping. Synthetic training sequence reached slide, jump, roll, vault, mantle, supply pickup, armor, rifle pickup/4 shots/reload/back stow, sword/2 hits. Dynamic pixel review and live menu entry/return regression remain pending at this checkpoint. Not human-operated or hardware-GPU acceptance; no cloth simulation or guarantee of all poses being intersection-free.
