extends "res://tests/test_durable_pulse.gd"
## Ordinary input only for all pickups, stow and grid placement. The bag is
## fragmented using genuine gear, not filled by injecting items or save rows.
var bag: Control
const GRID := 3
var move_requests: Array = []
const SAVE := "user://arc_campaign_v1.json"

func _has_world_pulse(target: Dictionary) -> bool:
	return pulse_rows().is_empty() and not target.taken and target.visual.visible and target.body.collision_layer != 0

func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size*0.5)

func _grid(cell: Vector2i) -> Button:
	return bag.find_child("Cell_%d_%d_%d" % [GRID,cell.x,cell.y],true,false) as Button

func _pointer(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position=pos
	e.global_position=pos
	e.button_index=MOUSE_BUTTON_LEFT
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed=down
	Input.parse_input_event(e)
	await frames(3)

func _motion(pos: Vector2, relative: Vector2, down: bool) -> void:
	var e := InputEventMouseMotion.new()
	e.position=pos
	e.global_position=pos
	e.relative=relative
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)
	await frames(3)

func _drop(source: Control, target: Control, label: String) -> bool:
	if not is_instance_valid(source) or not is_instance_valid(target): return check(false,"native drop controls exist "+label)
	var a := _center(source)
	var b := _center(target)
	await _motion(a,Vector2.ZERO,false)
	await _pointer(a,true)
	await _motion(a+Vector2(20,0),Vector2(20,0),true)
	var dragging := root.gui_is_dragging()
	var payload: Variant = root.gui_get_drag_data()
	await _motion(b,b-a-Vector2(20,0),true)
	await _pointer(b,false)
	return check(dragging and not root.gui_is_dragging(),"real native drag started and ended: "+label,{"payload":payload,"src":str(a),"dest":str(b),"requests":move_requests.duplicate(true)})

func _owned(id: String) -> Dictionary:
	for row: Dictionary in mission.melee.items:
		if row.id == id: return row
	return {}

func move_piece(id: String, destination: Vector2i) -> bool:
	var item := _owned(id)
	if not check(not item.is_empty() and not item.equipped, "ordinary stowed item available for drag: "+id): return false
	if item.cell == destination: return true
	if not await _drop(_grid(item.cell), _grid(destination), id): return false
	return check(_owned(id).get("cell") == destination and root.gui_is_drag_successful(),
		"ordinary accepted drag placed "+id, {"cell":str(_owned(id).get("cell"))})

func pickup_spawn_gear() -> bool:
	var axes: Array = mission.melee.targets.filter(func(row: Dictionary) -> bool: return row.weapon == "axe")
	if not check(axes.size() == 1, "authored optional axe exists"): return false
	var axe: Dictionary = axes[0]
	var pos: Vector3 = axe.body.global_position
	if not await _grounded(pos + Vector3(0,0,-1.5), "walk behind the authored axe"): return false
	var route = preload("res://tests/pine_survey_route.gd")
	if not await route.precise_move(self, pos + Vector3(0,0,-0.60), "planted reach facing the axe"): return false
	await ticks(30)
	var live: Dictionary = mission.get_ui_state()
	var skeleton: Skeleton3D = player.get_node("Model").skeleton
	if not check(live.get("interaction_id") == axe.id and live.get("interaction_ready"),
		"ordinary movement reaches the real axe pickup envelope",
		{"target":live.get("interaction_id"), "reach":str(skeleton.global_transform.affine_inverse()*pos),"can_pickup":mission.melee.can_pickup(axe),"can_reach":mission.melee.can_reach_pickup(axe),"floor":player.is_on_floor(),"speed":player.get_horizontal_speed(),"push":player.is_pushing,"motion":player.get_node("Model").pickup_motion.mode}): return false
	await tap_key(KEY_E)
	await ticks(115)
	if not check(axe.taken and not _owned("axe").is_empty(), "single E acquires only the authored axe"): return false
	await tap_key(KEY_F)
	await ticks(50)
	if not check(not _owned("axe").get("equipped", true), "actual F stows axe"): return false
	for row: Array in [["rifle",Vector3(-2.8,0,11.15)],["prism_fan",Vector3(-4.5,0,10.5)]]:
		if not await _grounded(row[1],"authored "+str(row[0])): return false
		var state: Dictionary = mission.get_ui_state()
		if not check(state.get("interaction_id") == row[0] and state.get("interaction_ready"),
			"real targeted ground pickup "+str(row[0]),{"actual":state.get("interaction_id")}): return false
		await tap_key(KEY_E)
		if not check(not _owned(row[0]).is_empty() and not _owned(row[0]).equipped,
			"actual E adds stowed item "+str(row[0])): return false
	return true

func pickup_live() -> bool:
	if not await pickup_spawn_gear(): return false
	bag = mission.get_node("HUD/WenrexaInventory")
	bag.weapon_move_requested.connect(func(id, grid, cell): move_requests.append([id,grid,str(cell)]))
	await tap_key(KEY_TAB)
	if not check(paused and bag.visible, "real Tab opens the normal backpack"): return false
	for row: Array in [["axe",Vector2i(7,2)],["rifle",Vector2i(1,2)],["prism_fan",Vector2i(4,2)]]:
		if not await move_piece(row[0],row[1]): return false
	await tap_key(KEY_TAB)
	if not await _grounded(PULSE_POINT, "world Pulse with fragmented backpack"): return false
	var target: Dictionary = physical_pulse_targets()[0]
	var state: Dictionary = mission.get_ui_state()
	var before := snapshot()
	var primary := FileAccess.get_sha256(SAVE)
	var backup := FileAccess.get_sha256(SAVE+".bak")
	var geometry: Array = mission.melee.items.duplicate(true)
	if not check(state.get("interaction_id") == PULSE and not state.get("interaction_ready")
		and _has_world_pulse(target) and geometry.size()==3,
		"normal inventory placement leaves no contiguous 2×3 despite remaining empty cells",
		{"items":geometry,"prompt":state.get("interaction_id"),"ready":state.get("interaction_ready")}): return false
	await tap_key(KEY_E)
	await ticks(8)
	if not check(_has_world_pulse(target) and mission.melee.items == geometry and snapshot() == before
		and FileAccess.get_sha256(SAVE)==primary and FileAccess.get_sha256(SAVE+".bak")==backup,
		"E with no contiguous space leaves world collision, inventory and both save files intact"): return false
	await tap_key(KEY_TAB)
	if not await move_piece("axe",Vector2i(7,0)): return false
	await tap_key(KEY_TAB)
	if not await super.pickup_live(): return false
	await tap_key(KEY_E)
	await ticks(8)
	return check(pulse_rows().size()==1 and target.taken and not target.visual.visible and target.body.collision_layer==0
		and snapshot()==before and FileAccess.get_sha256(SAVE)==primary and FileAccess.get_sha256(SAVE+".bak")==backup,
		"one fresh E after making contiguous room successfully transfers once, not an early reward")
