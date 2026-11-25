extends "res://tests/test_ridge_input.gd"
## Normal earned M6. View/B plus actual pointer drag; never calls drop handlers itself.
const SAVE := "user://arc_campaign_v1.json"
const GRID := 3
const FIRST := Vector2i(4,0)
const SECOND := Vector2i(7,0)
var bag: Control
var gun: Node
var move_requests: Array = []

func _pad(code: JoyButton) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)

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

func _rifle() -> Dictionary:
	for row: Dictionary in mission.melee.items:
		if row.get("id") == "rifle": return row
	return {}

func _probe() -> bool:
	gun = mission.firearm
	bag = mission.get_node("HUD").get("_inventory")
	bag.weapon_move_requested.connect(func(id, grid, cell): move_requests.append([id, grid, str(cell)]))
	var p := snapshot()
	var hash := FileAccess.get_sha256(SAVE)
	var backup := FileAccess.get_sha256(SAVE+".bak")
	await _pad(JOY_BUTTON_BACK)
	if not check(paused and bag.visible and bag.is_ancestor_of(root.gui_get_focus_owner()),"actual View opens and focuses backpack"): return false
	var main := get_button_named("Equipment_MainHand")
	if not await _drop(main,_grid(FIRST),"equipped rifle to first empty grid location"): return false
	if not check(root.gui_is_drag_successful() and gun.equipped and gun.holstering and gun.pending_inventory_move.get("cell") == FIRST,
		"first accepted drop queues actual animation and requested cell without mutating paused backpack"): return false
	if not await _drop(main,_grid(SECOND),"second drop while rifle stow is pending"): return false
	check(not root.gui_is_drag_successful() and gun.pending_inventory_move.get("cell") == FIRST
		and _rifle().get("equipped"),"busy second drop is rejected by GUI and cannot replace pending move",
		{"gui_drop_success":root.gui_is_drag_successful(),"queued_cell":str(gun.pending_inventory_move.get("cell"))})
	await _pad(JOY_BUTTON_B)
	await ticks(90)
	if not check(not paused and not gun.equipped and _rifle().get("cell") == FIRST,
		"mixed-input B resume commits rifle only to the first requested cell",{"cell":str(_rifle().get("cell"))}): return false
	await _pad(JOY_BUTTON_BACK)
	if not check(paused and bag.visible and bag.is_ancestor_of(root.gui_get_focus_owner()),"View reopening regains real inventory focus"): return false
	if not await _drop(_grid(FIRST),_grid(SECOND),"fresh stowed rifle move after resume/reopen"): return false
	var shown: Dictionary = bag.items[bag.weapon_item_index("rifle")]
	check(root.gui_is_drag_successful() and _rifle().get("cell") == SECOND and shown.get("cell") == SECOND and not _rifle().get("equipped"),
		"new ordinary drag after transfer is accepted and reflected by authority",{"gui":root.gui_is_drag_successful(),"row":_rifle(),"shown_cell":str(shown.get("cell")),"phase":mission.melee.phase,"busy":gun.holstering,"selected":bag.selected_weapon})
	await _pad(JOY_BUTTON_B)
	return check(not paused and snapshot()==p and FileAccess.get_sha256(SAVE)==hash and FileAccess.get_sha256(SAVE+".bak")==backup,
		"inventory movements and UI switches leave exact campaign files and active sortie unchanged")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await _deploy() and await _arm(): await _probe()
	finish()
