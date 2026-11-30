extends SceneTree
var failures := 0
var count := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
	count += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|") + message)
func ticks(n: int = 4) -> void:
	for i in n: await physics_frame
	await process_frame
func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func atomic_tap(code: Key) -> void:
	key(code, true)
	key(code, false)
func examples(node: Node) -> int:
	var found := 0
	if (node is Label or node is Button) and ("示例" in node.text or "example" in node.text.to_lower()):
		found += 1
	if node.name in ["Equipment_Ruby_ring","Equipment_Aqua_ring"]:
		found += 1
	for child in node.get_children(): found += examples(child)
	return found
func run() -> void:
	var field = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	await ticks(15)
	var hud = field.get_node("HUD")
	var inv: Control = hud._inventory
	check(inv.items.is_empty() and examples(inv) == 0, "fresh training inventory has no sample items or labels")
	field.player.global_position = Vector3(-5.3,.02,5.52)
	field.player.reset_physics_interpolation()
	await ticks(10)
	check(field.get_ui_state().interaction_id == "supply_a" and field.get_ui_state().interaction_ready, "actual supply point is in reach before the tap")
	hud._open_menu("inventory")
	await process_frame
	atomic_tap(KEY_E)
	hud._open_menu("")
	await ticks()
	check(field.cargo == 0, "E inside backpack cannot leak into gameplay on resume")
	atomic_tap(KEY_E)
	await ticks()
	check(field.cargo == 1 and field._targets[0].taken, "down+up between ticks picks the actual supply exactly once")
	check(inv.field_item_count() == 1 and inv.items.size() == 1 and inv.field_item_index("supply_a") >= 0, "only the acquired supply is displayed in the live backpack")
	await ticks(8)
	check(field.cargo == 1, "no automatic second pickup on subsequent frames")
	atomic_tap(KEY_TAB)
	await ticks()
	check(inv.visible and paused and inv.items.size() == 1, "real Tab reopens backpack with one live item")
	if inv.get("details_value") != null:
		check("生命" in inv.details_value.text and "体力" in inv.details_value.text, "visible status reads live health and stamina")
	else:
		check(false, "visible status reads live health and stamina")
	print("ARC_LIVE_PICKUP_SUMMARY %d checks %d failures" % [count,failures])
	quit(int(failures != 0))
