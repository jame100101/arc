extends SceneTree
var failures := 0
var assertions := 0
var field: Node
var hud: Node
var inventory: Control
var captures := "res://artifacts/wenrexa"
func _initialize() -> void:
	run.call_deferred()
func tick(n := 4) -> void:
	for i in n: await process_frame
func check(ok: bool, title: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|") + title)
func tap(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await tick(3)
func point(design: Vector2) -> Vector2:
	return inventory.canvas.position + design * inventory.canvas.scale
func click(design: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	var p := point(design)
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await tick(2)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = which
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and which == MOUSE_BUTTON_LEFT else 0
		event.pressed = down
		Input.parse_input_event(event)
		await tick(3)
func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := captures + "/" + name + ".png"
	check(image.save_png(path) == OK, "Runtime capture " + name)
func drag(from_design: Vector2, to_design: Vector2) -> void:
	var start := point(from_design)
	var target := point(to_design)
	var press := InputEventMouseButton.new()
	press.position = start
	press.global_position = start
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	Input.parse_input_event(press)
	await tick(2)
	var previous := start
	for i in range(1,9):
		var motion := InputEventMouseMotion.new()
		motion.position = start.lerp(target,float(i)/8.0)
		motion.global_position = motion.position
		motion.relative = motion.position - previous
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		previous = motion.position
		Input.parse_input_event(motion)
		await tick(2)
	var release := InputEventMouseButton.new()
	release.position = target
	release.global_position = target
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	Input.parse_input_event(release)
	await tick(4)
func audio_count(node: Node) -> int:
	var amount := 1 if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D else 0
	for child in node.get_children(): amount += audio_count(child)
	return amount
func run() -> void:
	root.size = Vector2i(1920,1080)
	for arg in OS.get_cmdline_user_args():
		if arg == "--720": root.size = Vector2i(1280,720)
		if arg == "--1440": root.size = Vector2i(2560,1440)
		if arg == "--compact": root.size = Vector2i(1180,812)
	field = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	await tick(20)
	hud = field.get_node("HUD")
	inventory = hud._inventory
	check(not inventory.visible, "Inventory starts closed")
	await tap(KEY_TAB)
	check(paused and inventory.visible and hud._menu == "inventory", "Tab opens inventory and pauses gameplay")
	var dimmer: ColorRect = inventory.get_node_or_null("SceneDimmer")
	check(dimmer != null and dimmer.get_rect().is_equal_approx(Rect2(Vector2.ZERO, inventory.size))
		and dimmer.get_index() < inventory.canvas.get_index()
		and dimmer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Scene dimmer covers the whole viewport without bands or input interception")
	check(inventory.grids.size() == 6 and inventory.cells.size() == 252, "Six native grids, 252 interactive cells")
	check(inventory.items.is_empty(), "No fabricated items in a new backpack")
	check(not field.player.input_enabled, "Player input isolated while inventory is open")
	await capture("01-inventory-empty")
	# Controlled live manifest seam: the backing mission owns these rows.
	field._targets[0]["taken"] = true
	field.cargo = 1
	hud._refresh_inventory_state()
	check(inventory.items.size()==1 and inventory.items[0].field_id=="supply_a", "Only the live supply row appears")
	await click(Vector2(1303,310))
	check(inventory.selected == 0, "Native cell mouse click selects live cargo")
	await click(Vector2(1303,310),MOUSE_BUTTON_RIGHT)
	check(inventory.items.size() == 1 and inventory.items[0].grid == 0 and inventory.item_at(1,Vector2i.ZERO) == -1, "Right-click transfers cargo and clears the source")
	check(not inventory.move_item(0,4,Vector2i(9,9)), "Out-of-bounds move rejected")
	check(inventory.items.size() == 1 and inventory.items[0].grid == 0, "Rejected movement preserves the current slot")
	await tick(3)
	await capture("02-inventory-interaction")
	await click(Vector2(712,733))
	check(not inventory.details_panel.visible, "Details button hides attribute body")
	await click(Vector2(712,733))
	check(inventory.details_panel.visible, "Details button restores attribute body")
	await click(Vector2(712,690))
	check(inventory.selected_info.text.begins_with("ABILITIES"), "Abilities button opens action guide")
	inventory.set_field_state({"supplies":2,"battery":true,"powered":false})
	check(inventory.status_line.text.contains("实际物资 2/2") and inventory.status_line.text.contains("1/1"), "Actual mission counts are visible")
	await tap(KEY_TAB)
	check(not paused and not inventory.visible and field.player.input_enabled, "Tab closes inventory and restores player input")
	await tap(KEY_TAB)
	check(inventory.items.size() == 1 and inventory.items[0].grid == 0, "Closing and reopening preserves inventory arrangement")
	await tap(KEY_ESCAPE)
	check(not paused and not inventory.visible, "Escape closes inventory")
	await tap(KEY_TAB)
	await click(Vector2(2442,155))
	check(not paused and not inventory.visible, "Close button restores gameplay")
	check(audio_count(field) == 0, "No audio nodes were introduced")
	await tick(6)
	await capture("03-gameplay-preserved")
	print("WENREXA_RESULT|assertions=%d|failures=%d" % [assertions,failures])
	quit(1 if failures else 0)
