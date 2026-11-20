extends "res://tests/test_ridge_signal_input.gd"
## QA only: authored scene, earned profile, actual synthetic key/mouse events.
const FAN := "prism_fan"
const PULSE := "pulse_projector"
const ORIGINAL := "rifle"
const FAN_NAME := "折光扇"
const PULSE_NAME := "晨星脉冲器"
const FAN_PICKUP_DEFAULT := Vector3(-4.5,0,10.5) # replace with exact authored spawn via --fan-at
const PULSE_PICKUP := Vector3(-2.8,0,9.8)
var ui: CanvasLayer
var gun: Node3D
var bag: Control
var cam: Camera3D
var fan_pickup := FAN_PICKUP_DEFAULT
var clear_pos := Vector3(4.7,0,9.05) # probe only, no accepted claim absent physical gate
var masked_pos := Vector3(11.3,0,2.9)
var geometry := {}
var ammo_by_id := {}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fan-at="): fan_pickup = _position(arg.substr(9), fan_pickup)
		if arg.begins_with("--clear-at="): clear_pos = _position(arg.substr(11), clear_pos)
		if arg.begins_with("--masked-at="): masked_pos = _position(arg.substr(12), masked_pos)
	super._initialize()

func _position(arg: String, fallback: Vector3) -> Vector3:
	var a := arg.split(",")
	if a.size() != 3 or not a[0].is_valid_float() or not a[1].is_valid_float() or not a[2].is_valid_float(): return fallback
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

func _live() -> Dictionary:
	return ui.get("_instruments").combat_values(mission.get_ui_state())

func _ui_geometry() -> Dictionary:
	var d := {"canvas":str(bag.canvas.get_global_rect()),"slot":str(bag.weapon_slots["main"].get_global_rect()),
		"map":str(ui.get("_instruments").MAP_PANEL),"status":str(ui.get("_instruments").STATUS_PANEL)}
	for grid: Dictionary in bag.grids: d[str(grid.name)] = [str(grid.origin),str(grid.dim)]
	return d

func _wait_equipped(id: String) -> bool:
	for i in 160:
		if gun.equipped_item_id() == id and not paused: break
		await ticks()
	await ticks(24)
	var live := _live()
	return check(not paused and cam == root.get_camera_3d() and gun.equipped_item_id() == id
		and live.display.kind == id and live.display.show_ammo and mission.get_ui_state().get("melee", {}).get("main_hand") == id,
		"actual authoritative selection and live HUD agree: " + id,live)

func _switch_original() -> bool:
	if gun.equipped_item_id() != ORIGINAL: await tap_key(KEY_5)
	return await _wait_equipped(ORIGINAL)

func _arm() -> bool:
	return await _switch_original() if is_instance_valid(gun) and gun.owns_rifle() else await super._arm()

func _select_item(id: String, expected_name: String) -> bool:
	await tap_key(KEY_TAB)
	await frames(5)
	if not check(paused and bag.is_visible_in_tree(),"real backpack opened"): return false
	var current_geometry := _ui_geometry()
	if geometry.is_empty(): geometry = current_geometry
	if not check(geometry == current_geometry, "backpack grid and sampled HUD geometry unchanged through switches",current_geometry): return false
	var seen: Array[String] = []
	for item: Dictionary in bag.items:
		if str(item.get("weapon_id","")) in [ORIGINAL,PULSE,FAN]: seen.append(str(item.get("weapon_id")))
	if not check(seen.count(ORIGINAL)==1 and seen.count(PULSE)==1 and seen.count(FAN)==1,
		"all three owned identities coexist exactly once in actual backpack manifest",{"items":seen}): return false
	var i: int = bag.weapon_item_index(id)
	if not check(i>=0,"selected real item exists: "+id): return false
	var record: Dictionary = bag.items[i]
	var cell: Vector2i = record.cell
	var button := bag.find_child("Cell_%d_%d_%d" % [record.grid,cell.x,cell.y],true,false) as Button
	if not check(record.get("name")==expected_name and not record.get("equipped",false) and button!=null and await click(button),
		"clicked original backpack cell for "+id,{"item":record.get("name"),"span":str(record.span)}): return false
	if not check(bag.selected==i and bag.selected_info.text.contains(expected_name) and await click(bag.weapon_action),
		"correct actual details and real equip button: "+id,{"copy":bag.selected_info.text}): return false
	await tap_key(KEY_TAB)
	return await _wait_equipped(id)

func _pickup(id: String, name: String, at: Vector3) -> bool:
	if not await _grounded(at, "authored "+id+" pickup"): return false
	await ticks(4)
	var state: Dictionary = mission.get_ui_state()
	if not check(state.get("interaction_ready",false) and state.get("interaction_id","")==id
		and str(state.get("interaction_name","")).contains(name),
		"live actual pickup prompt: "+name,{"id":state.get("interaction_id"),"copy":state.get("interaction_name")}): return false
	await tap_key(KEY_E)
	await ticks(15)
	return check(mission.get_ui_state().get("melee",{}).get("items",[]).any(func(item):return item.get("id","")==id),
		"raw E added authored item to real manifest: "+id)

func _look(at: Vector3) -> void:
	var rig: CameraRig = player.get_node("CameraRig")
	_mouse_edge(MOUSE_BUTTON_RIGHT,true)
	for i in 23:
		var aim := (at-cam.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-aim.x,-aim.z)-rig.yaw,-PI,PI),-0.28,0.28),
			clampf(asin(aim.y)-rig.pitch,-0.22,0.22))
		await ticks()

func _held(n: int) -> void:
	_mouse_edge(MOUSE_BUTTON_LEFT,true)
	await ticks(n)

func _let_go(n: int = 18) -> void:
	_mouse_edge(MOUSE_BUTTON_LEFT,false)
	await ticks(n)

func _remember(id: String) -> void:
	var live := _live()
	ammo_by_id[id]=Vector2i(live.ammo,live.reserve)

func _retained(id: String) -> bool:
	var live := _live()
	var pair := Vector2i(live.ammo,live.reserve)
	return check(pair==ammo_by_id[id],"switch back retains independent finite pool: "+id,{"actual":str(pair),"expected":str(ammo_by_id[id])})

func _exercise_repeat() -> bool:
	var before := _live()
	var serial := int(gun.shot_serial)
	await _held(44)
	await _let_go()
	var after := _live()
	var spent := int(after.ammo)-int(before.ammo)
	if not check(spent<=-2 and spent>=-7 and after.reserve==before.reserve and gun.shot_serial>serial,
		"original ordinary held input repeats finitely",{"rounds":-spent,"reserve":after.reserve}): return false
	_remember(ORIGINAL)
	return true

func _exercise_pulse() -> bool:
	var before := _live()
	var serial := int(gun.shot_serial)
	await _held(19)
	var partial := _live()
	await _let_go(60)
	if not check(partial.get("charging",false) and gun.shot_serial==serial and _live().ammo==before.ammo,
		"pulse early release cancels normal charge without spending"): return false
	await _held(123)
	await _let_go()
	var after := _live()
	if not check(gun.shot_serial==serial+1 and after.ammo==before.ammo-1 and after.reserve==before.reserve,
		"pulse completed held charge spends one only"): return false
	_remember(PULSE)
	return true

func _exercise_fan() -> bool:
	var before := _live()
	var count := int(gun.shots_fired)
	var serial := int(gun.shot_serial)
	await _held(16)
	var early := _live()
	if not check(gun.shots_fired==count+1 and early.ammo==before.ammo-1 and not early.get("charging",false),
		"fan fires immediately without pulse-style sustained charge",early):
		await _let_go()
		return false
	await ticks(110)
	if not check(gun.shots_fired==count+1 and gun.shot_serial==serial+1,"fan long hold cannot repeat"):
		await _let_go()
		return false
	await _let_go(45)
	await _held(16)
	await _let_go()
	var after := _live()
	if not check(gun.shots_fired==count+2 and gun.shot_serial==serial+2
		and after.ammo==before.ammo-2 and after.reserve==before.reserve,
		"fan actual release/repress commits a new shot and one cell only"): return false
	_remember(FAN)
	return true

func _actors_at_lane() -> Array[Node3D]:
	var answer: Array[Node3D] = []
	var jammer: Node3D = mission.get("side_jammer")
	var inspector: Node3D = mission.get("side_inspector")
	if is_instance_valid(jammer) and is_instance_valid(inspector): answer.assign([jammer,inspector])
	return answer

func _contact_point(actor: Node3D, slot: int) -> Vector3:
	for node in actor.get_children():
		if node is CollisionShape3D and not node.disabled and node.shape != null: return node.global_position
	return actor.global_position+Vector3.UP*(0.675 if slot==0 else 0.645)

func _blocking(origin: Vector3, end: Vector3) -> Dictionary:
	var p := PhysicsRayQueryParameters3D.create(origin,end,11,[player.get_rid()])
	p.hit_from_inside=true
	return mission.get_world_3d().direct_space_state.intersect_ray(p)

func _muzzle() -> Vector3:
	var pose: Node = gun.get("pose")
	if is_instance_valid(pose):
		var barrel: Node3D = pose.weapon.find_child("Muzzle",true,false)
		if is_instance_valid(barrel): return pose.muzzle_world
	return Vector3.INF

func _dual_or_masked(masked: bool) -> bool:
	var marker := masked_pos if masked else clear_pos
	if masked:
		for point in [Vector3(8,0,11),Vector3(12.1,0,7),Vector3(12.1,0,3.0)]:
			if not await _grounded(point,"actual detour avoids cover footprint"): return false
	if not await _grounded(marker,"actual candidate geometry probe waypoint"): return false
	var actors := _actors_at_lane()
	if not check(actors.size()==2 and actors.all(func(x):return not x.is_disabled()),"both real side actors are live"): return false
	if masked:
		await tap_key(KEY_C)
		await ticks(24)
		if not check(player.is_crouched,"normal crouch uses authored waist-height cover"): return false
	await _look((_contact_point(actors[0],0)+_contact_point(actors[1],1))*0.5)
	var rig: CameraRig = player.get_node("CameraRig")
	for i in 26:
		var sample_origin := _muzzle()
		if not sample_origin.is_finite(): break
		var aim_actor: Node3D = actors[1]
		var nearby_scout: Node3D = mission.get("side_reinforcement")
		if masked and is_instance_valid(nearby_scout) and float(nearby_scout.get("_health")) > 0.0:
			aim_actor = nearby_scout
		var forward_mid := ((_contact_point(actors[0],0)-sample_origin).normalized()
			+ (_contact_point(aim_actor,1)-sample_origin).normalized()).normalized()
		rig.add_look(clampf(wrapf(atan2(-forward_mid.x,-forward_mid.z)-rig.yaw,-PI,PI),-0.11,0.11),
			clampf(asin(forward_mid.y)-rig.pitch,-0.11,0.11))
		await ticks()
	var origin := _muzzle()
	if not check(origin.is_finite(),"present gun exposes actual muzzle marker, not test substitute"): return false
	var hits: Array[int] = []
	var marks: Array[int] = []
	var blocks: Array[bool] = []
	var types: Array[String] = []
	var in_wedge: Array[bool] = []
	var forward := -cam.global_transform.basis.z
	if masked:
		var scout: Node3D = mission.get("side_reinforcement")
		if is_instance_valid(scout) and float(scout.get("_health")) > 0.0: actors.append(scout)
	var authored_cover_count := 0
	var eligible_count := 0
	for i in actors.size():
		var target := _contact_point(actors[i],i)
		var offset := target-origin
		var depth := offset.dot(forward)
		var side := forward.cross(Vector3.UP).normalized()
		var up := side.cross(forward).normalized()
		in_wedge.append(offset.length() <= 6.0 and depth > 0.0
			and absf(offset.dot(side)) <= depth*tan(deg_to_rad(36.0)) and absf(offset.dot(up)) <= depth*0.40)
		var result := _blocking(origin,target)
		var collider: Variant = result.get("collider")
		hits.append(int(actors[i].get("accepted_hits")))
		marks.append(int(actors[i].get("_last_melee")))
		blocks.append(collider != actors[i])
		types.append(str(collider))
		if in_wedge[i] and not blocks[i]: eligible_count += 1
		if in_wedge[i] and collider is StaticBody3D and str(collider.name).begins_with("Cover"): authored_cover_count += 1
	var valid := eligible_count == 2 if not masked else eligible_count == 1 and authored_cover_count >= 1
	if not check(valid,"authored pre-shot stand/muzzle geometry gate",{"blocked":blocks,"colliders":types,"in_wedge":in_wedge,"at":str(player.global_position),"origin":str(origin),"forward":str(forward),"positions":[str(actors[0].global_position),str(actors[1].global_position)]}): return false
	var before := int(_live().ammo)
	var serial := int(gun.shot_serial)
	await _held(16)
	await _let_go()
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	if not check(gun.shot_serial==serial+1 and _live().ammo==before-1,"one fan serial and one spent cell for the complete wedge"): return false
	for i in actors.size():
		var should_hit := in_wedge[i] and not blocks[i]
		var expected := hits[i]+int(should_hit)
		if not check(int(actors[i].get("accepted_hits"))==expected and int(actors[i].get("_last_melee"))==marks[i]
			and (not should_hit or int(actors[i].get("_last_rifle"))==gun.shot_serial),
			"live receiver counted once if clear, never if blocked; melee lane unchanged",{"slot":i,"blocked":blocks[i],"expected":expected,"actual":actors[i].get("accepted_hits")}): return false
	return check(gun.last_prism_hit_ids.size()==(1 if masked else 2), "shot telemetry agrees with independent receiver deltas")

func _run_prism() -> bool:
	ui=mission.get_node("HUD")
	gun=mission.get("firearm")
	bag=ui.get("_inventory")
	cam=root.get_camera_3d()
	if not await super._arm(): return false
	if not await _pickup(PULSE,PULSE_NAME,PULSE_PICKUP) or not await _pickup(FAN,FAN_NAME,fan_pickup): return false
	if mode == "visual":
		if not await _select_item(FAN,FAN_NAME): return false
		await _look(Vector3(3.2,1.0,2.7))
		return await _capture("01-ridge-prism-equipped.png")
	if mode in ["clear","masked"]:
		return await _select_item(FAN,FAN_NAME) and await _dual_or_masked(mode=="masked")
	var south := Vector3(0,1.0,16.7)
	await _look(south)
	if not await _exercise_repeat() or not await _select_item(PULSE,PULSE_NAME): return false
	await _look(south)
	if not await _exercise_pulse() or not await _select_item(FAN,FAN_NAME): return false
	await _look(south)
	if not await _exercise_fan() or not _pending_signal([], "three actual pickups and weapon operations do not pay or advance objective"): return false
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	if not await _switch_original() or not _retained(ORIGINAL): return false
	if not await _select_item(PULSE,PULSE_NAME) or not _retained(PULSE): return false
	if not await _select_item(FAN,FAN_NAME) or not _retained(FAN): return false
	if not await _switch_original(): return false
	if not await _run_sample(false) or not await _run_exit() or not _receipt("extracted",1,1): return false
	return await return_after_settlement()

func run() -> void:
	root.size=VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"optional prism equipped frame has renderer and writable output"): finish(); return
		RenderingServer.render_loop_enabled = false
	if mode == "visual" and visual_dir.is_empty():
		check(false,"visual capture requires an output directory"); finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal menu loaded"): finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign),"normal authority available"): finish(); return
	if await _deploy_signal(): check(await _run_prism(),"prism mode reached final intended gate")
	_mouse_edge(MOUSE_BUTTON_LEFT,false)
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	finish()
