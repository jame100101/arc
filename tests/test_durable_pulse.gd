extends "res://tests/test_ridge_signal_input.gd"
## Independent real-route durable weapon checks, no save mutation or campaign mutator.
const PULSE := "pulse_projector"
const DISPLAY_NAME := "晨星脉冲器"
const PULSE_POINT := Vector3(-2.8,0,9.8)
const RECOVERED := "ridge_pulse_recovered"
const TRAINING_SCENE := "res://scenes/field_run.tscn"
var base_stash := {}
var base_receipts := {}
var camera: Camera3D

func count_entitlement() -> int:
	return int(snapshot().get("stash",{}).get(PULSE,0))

func manifest() -> Array:
	return mission.get_ui_state().get("melee",{}).get("items",[])

func pulse_rows() -> Array:
	return manifest().filter(func(row):return row.get("id","")==PULSE)

func physical_pulse_targets() -> Array:
	return mission.get("firearm").targets.filter(func(row):return row.get("id","")==PULSE)

func _snapshot_base() -> void:
	var p := snapshot()
	base_stash = p.get("stash",{}).duplicate(true)
	base_receipts = p.get("receipts",{}).duplicate(true)

func pickup_live() -> bool:
	if not check(count_entitlement()==0 and pulse_rows().is_empty() and physical_pulse_targets().size()==1,
		"no entitlement or inventory issue before real optional pickup is earned"): return false
	if not await _grounded(PULSE_POINT, "real optional pulse pickup"): return false
	await ticks(4)
	var active: Dictionary = mission.get_ui_state()
	if not check(active.get("interaction_ready") and active.get("interaction_id")==PULSE
		and str(active.get("interaction_name")).contains(DISPLAY_NAME),"real pulse authored world prompt",{"prompt":active.get("interaction_id")}): return false
	await tap_key(KEY_E)
	await ticks(18)
	var target: Dictionary = physical_pulse_targets()[0]
	if not check(pulse_rows().size()==1 and bool(target.taken) and not target.visual.visible,
		"actual E records one stowed pulse and hides its world pickup", {"rows":pulse_rows()}): return false
	return check(count_entitlement()==0 and snapshot().get("receipts",{})==base_receipts
		and snapshot().get("stash",{})==base_stash and not RECOVERED in snapshot().get("active",{}).get("interactions",[]),
		"pre-exit inventory possession does not mint durable entitlement or trusted extraction event")

func same_stash(actual: Dictionary, expected: Dictionary) -> bool:
	if actual.size()!=expected.size(): return false
	for key in expected:
		if not actual.has(key) or float(actual[key])!=float(expected[key]): return false
	return true

func check_receipt(outcome: String, expect_entitlement: int, expect_archive: int) -> bool:
	var p := snapshot()
	var receipts: Dictionary = p.get("receipts",{})
	var row: Dictionary = receipts.get(_sortie_id,{})
	var rewards: Dictionary = row.get("rewards",{})
	var prior_ok := true
	for id in base_receipts:
		if base_receipts[id] != receipts.get(id): prior_ok = false
	var expect_stash := base_stash.duplicate(true)
	if expect_entitlement>0: expect_stash[PULSE] = int(expect_stash.get(PULSE,0)) + expect_entitlement
	if expect_archive>0: expect_stash[ARCHIVE] = int(expect_stash.get(ARCHIVE,0)) + expect_archive
	var expect_reward := {}
	if expect_entitlement>0: expect_reward[PULSE]=expect_entitlement
	if expect_archive>0: expect_reward[ARCHIVE]=expect_archive
	var award_ok := rewards.size()==expect_reward.size()
	for key in expect_reward: award_ok = award_ok and int(rewards.get(key,0))==expect_reward[key]
	return check(prior_ok and receipts.size()==base_receipts.size()+1 and row.get("mission_id")==SIDE and row.get("outcome")==outcome
		and p.get("active",{}).is_empty() and same_stash(p.get("stash",{}),expect_stash) and award_ok and _base_m6(p),
		"one actual terminal receipt and exact expected stash for "+outcome,{"receipt":row,"stash":p.get("stash"),"expected_award":expect_reward})

func _finish_with_pickup() -> bool:
	if not await pickup_live() or not await _run_sample(false): return false
	if not check(count_entitlement()==0 and snapshot().get("stash",{})==base_stash,
		"original sample is complete but durable gear still not authorized before exit"): return false
	if not await _run_exit() or not check_receipt("extracted",1,1-_start_reward): return false
	if not await return_after_settlement(): return false
	var p := snapshot()
	return check(p.get("active",{}).is_empty() and count_entitlement()==1 and int(p.get("stash",{}).get(ARCHIVE))==1,
		"normal actual Return preserves exactly one durable pulse and exactly one original archive")

func _fail_with_pickup() -> bool:
	if not await pickup_live() or not await _grounded(RELAY,"actual jammer reach for failure"): return false
	var jammer: Node3D = mission.get("side_jammer")
	for i in 3500:
		if paused: break
		await ticks()
	if not check(paused and int(mission.get_player_stats().get("health",1))<=0 and jammer.landed_pulses>0,
		"real pulse hazards failed this sortie without QA damage injection"): return false
	if not check_receipt("failed",0,0) or not await return_after_settlement(): return false
	if not await _deploy_signal(): return false
	return check(count_entitlement()==0 and pulse_rows().is_empty() and physical_pulse_targets().size()==1,
		"normal retry obtains no issue and original pickup exists after failed extraction")

func _basic_owned_route() -> bool:
	var physical := physical_pulse_targets()
	if not check(count_entitlement()==1 and pulse_rows().is_empty() and physical.size()==1
			and not physical[0].taken and physical[0].visual.visible and physical[0].body.collision_layer!=0,
			"owned Basic preparation still goes in without Pulse and keeps actual pickup"): return false
	if not await _grounded(PULSE_POINT,"actual Basic fallback pickup"): return false
	await ticks(6)
	if not check(mission.get_ui_state().get("interaction_id","")==PULSE,"Basic route can still reach the physical pickup"): return false
	await tap_key(KEY_E)
	await ticks(10)
	if not check(count_entitlement()==1 and pulse_rows().size()==1 and physical[0].taken,
			"Basic can physically pick up a local copy without increasing ownership"): return false
	return await abandon() and check_receipt("abandoned",0,0)

func _issue_and_equip() -> bool:
	var rifle: Node3D = mission.get("firearm")
	var owned := pulse_rows()
	var physical := physical_pulse_targets()
	var collectible := []
	for item in physical:
		if not item.taken or item.visual.visible or item.body.collision_layer!=0 or rifle.can_pickup(item): collectible.append(item)
	if not check(count_entitlement()==1 and owned.size()==1 and not owned[0].get("equipped",false)
		and collectible.is_empty() and rifle.equipped_item_id().is_empty(),
		"fresh real side deploy issues one stowed pulse and suppresses duplicate pickup target",{"rows":owned,"collectible":collectible.size(),"hidden_internal_rows":physical.size()}): return false
	if not await _grounded(PULSE_POINT,"former actual pickup position"): return false
	await ticks(5)
	var live: Dictionary = mission.get_ui_state()
	if not check(live.get("interaction_id","")!=PULSE,"former world pulse no longer offers duplicate prompt"): return false
	await tap_key(KEY_E)
	await ticks(6)
	if not check(pulse_rows().size()==1,"actual E at former position cannot duplicate issued item"): return false
	var hud := mission.get_node("HUD")
	var bag: Control = hud.get("_inventory")
	camera = root.get_camera_3d()
	await tap_key(KEY_TAB)
	await frames(4)
	var index: int = bag.weapon_item_index(PULSE)
	if not check(paused and bag.is_visible_in_tree() and index>=0,"actual backpack opened with issued entry"): return false
	var row: Dictionary = bag.items[index]
	var cell: Vector2i = row.cell
	var tile := bag.find_child("Cell_%d_%d_%d" %[row.grid,cell.x,cell.y],true,false) as Button
	if not check(tile!=null and await click(tile) and bag.selected==index
		and str(bag.selected_info.text).contains(DISPLAY_NAME) and await click(bag.weapon_action),
		"raw cell and actual equip-button select issued weapon in existing UI"): return false
	await tap_key(KEY_TAB)
	await ticks(46)
	var shown: Dictionary = hud.get("_instruments").combat_values(mission.get_ui_state())
	return check(not paused and root.get_camera_3d()==camera and rifle.equipped_item_id()==PULSE
		and shown.display.kind==PULSE and shown.ammo==5 and shown.reserve==15 and shown.capacity==5
		and pulse_rows().size()==1 and count_entitlement()==1,
		"issued stowed weapon actually equips with independent fresh 5/15",shown)

func _fresh_reissue() -> bool:
	if not await _issue_and_equip(): return false
	var rifle: Node3D = mission.get("firearm")
	var rig: CameraRig = player.get_node("CameraRig")
	var shots := int(rifle.shots_fired)
	for i in 24:
		var aim := (Vector3(-2.8,1.2,16.7)-camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-aim.x,-aim.z)-rig.yaw,-PI,PI),-0.30,0.30),
			clampf(asin(aim.y)-rig.pitch,-0.22,0.22))
		await ticks()
	_mouse_edge(MOUSE_BUTTON_LEFT,true)
	await ticks(90)
	_mouse_edge(MOUSE_BUTTON_LEFT,false)
	await ticks(12)
	if not check(rifle.shots_fired==shots+1 and rifle.hud_snapshot().ammo==4 and rifle.hud_snapshot().reserve==15
		and count_entitlement()==1,"real charge uses one sortie-local cell without changing durable amount"): return false
	if not await abandon() or not check_receipt("abandoned",0,0): return false
	if not await _deploy_signal(true): return false
	return await _issue_and_equip()

func _replay_no_award() -> bool:
	if not await _issue_and_equip(): return false
	# Equip original through the existing helper so the original side route remains the control.
	if not await _run_sample(false) or not await _run_exit() or not check_receipt("extracted",0,0): return false
	return await return_after_settlement()

func _scope() -> bool:
	if not check(count_entitlement()==1,"authentic earned pulse is present before scope check"): return false
	var menu := current_scene
	if mode=="scope-training":
		if not check(await click(get_button_named("Map_training")),"actual training choice"): return false
		if not check(await click(menu.start_button) and await wait_scene(TRAINING_SCENE),"normal training world opened"): return false
	else:
		if not check(await click(get_button_named("Map_campaign")),"normal campaign carousel opened"): return false
		for target in ["pine_survey","depot_dispatch","floodway_transit", ID]:
			if not check(await click(get_button_named("MissionNext")) and menu.entries[menu.selected].get("mission_id")==target,
				"actual main carousel selected "+target): return false
		if not check(await click(menu.start_button) and await wait_scene(RIDGE),"normal main Ridge world opened"): return false
	mission=current_scene
	player=mission.get_node("Player")
	await ticks(18)
	return check(pulse_rows().is_empty() and physical_pulse_targets().is_empty() and count_entitlement()==1,
		"out-of-scope world has no issued pulse or authored pulse target despite saved entitlement")

func _arm() -> bool:
	var gun: Node3D = mission.get("firearm")
	if not gun.owns_rifle(): return await super._arm()
	if gun.equipped_item_id()!="rifle": await tap_key(KEY_5)
	for i in 140:
		if gun.equipped_item_id()=="rifle": break
		await ticks()
	return check(gun.equipped_item_id()=="rifle","normal 5 equipped original rifle")

func run() -> void:
	root.size=VIEW
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal menu loaded"): finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign),"campaign authority exists"): finish(); return
	_snapshot_base()
	if mode.begins_with("scope-"):
		check(await _scope(),"scope trial final gate")
	elif await _deploy_signal(mode in ["issue","replay"]):
		match mode:
			"recover","recover-old": check(await _finish_with_pickup(),"actual recovery reached final gate")
			"abandon":
				if await pickup_live() and await abandon(): check_receipt("abandoned",0,0)
			"failed": check(await _fail_with_pickup(),"actual failed and retry route reached final gate")
			"basic": check(await _basic_owned_route(),"owned Basic route reached final gate")
			"issue": check(await _fresh_reissue(),"fresh-process issue and subsequent sortie reset reached final gate")
			"replay": check(await _replay_no_award(),"actual repeat reached final zero-payout gate")
			_: check(false,"unknown durable mode "+mode)
	finish()
