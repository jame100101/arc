# Rifle ownership and inventory checkpoint

Base: ae1c19239a6277093e94fb0f0477e434caba1193. This is a bounded gameplay increment, not full-game or animation acceptance.

Training range now has one physical rifle pickup. Hold E using the existing mission distance/visibility and interruption rules to put it into the 2x4 weapon backpack. 5 only equips an owned rifle. Shared slots and drag paths use the same inventory manifest; outgoing melee hands and rifle packing are transactional. Full backpack rejection retains ownership and hand state. Equip/stow never refills ammunition; run restart resets the pickup and the original 24/96 ammunition.

No new hand acquisition or back-stow animation was created. Pickup currently uses generic held interaction, not a newly verified hand-contact animation. No existing pose/animation assets changed. There is no new weapon-dropping UI. Non-training maps create no rifle at whitebox coordinates: they require a validated `rifle_pickup_position()` contract. Without it, 5 explains the missing placement. Pine Forest's adapter and menu enablement are outside this commit.

## Verification

Godot 4.6.3 cloud, fixed 60 Hz synthetic inputs:
- 27 inventory checks: ownership, interrupted hold, unique commit, rifle/sword/shield switching, valid non-overlapping full-backpack layout, narrow-space preview denial, atomic rollback, drag, restart, unregistered map fallback, correct HUD feedback.
- 40 original firearm checks: original shooting/reloading/cadence/cover/ammunition/menu interruption. Only setup adds the owned rifle through its pickup authority; original assertions/tolerances remain.
- Existing interaction 34, drag identity 15, drag close 10, restart release 13 passed.
- Legacy melee inventory has 8 identical failures on candidate and unmodified baseline (old slot/retired two-hand assumptions); not reported as passing or hidden.
- Initial firearm 60-second run timed out; a bounded 240-second retry completed. Initial new test referenced `FieldHUD` instead of `HUD`; failure retained, test corrected.
- Independent review found ignored failed rifle stow during melee pickup and misleading melee detail text; both fixed and rechecked.

Real Godot window render, Mesa llvmpipe software, diagnostic local fonts: ground model, normal gameplay prompt, backpack item and details captured. First actual render exposed an old HUD fallback labeling rifle as battery. Corrected dedicated rifle text, blocked reason and pickup feedback; follow-up prompt now names the rifle. Rendering is scripted and not user OS gameplay, hardware performance, remote binary-font acceptance, full resolution matrix, or animation acceptance. Initial 90-second attempt produced no image and audio-device fallback; bounded fixed-step Dummy-audio render completed. V-sync support warning remains a diagnostic-driver limitation.

## Concurrent-map merge contract

This commit's `field_hud.gd` is based on exact remote ae1c and adds only rifle-specific pickup/toast/blocked text. The separate uncommitted Pine HUD (`fc227763...`) adds `objective_zh` fallback and the detached `_bind` guard. They are non-overlapping: merge both against the newest remote head, never replace the whole HUD with the older Pine snapshot. Do not overwrite maps, fonts, README, user edits or pending map changes.
