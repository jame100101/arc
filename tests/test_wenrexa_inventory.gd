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
	check(inventory.items.size() == 23, "All 23 reference inventory items populated")
	check(not field.player.input_enabled, "Player input isolated while inventory is open")
	await tick(6)
	await capture("01-inventory-reference")
	var wheel := InputEventMouseButton.new()
	wheel.position = point(Vector2(400,800))
	wheel.global_position = wheel.position
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await tick(3)
	check(inventory.details_scroll.scroll_vertical > 0, "Attribute panel supports native wheel scrolling")
	wheel.pressed = false
	Input.parse_input_event(wheel)
	await tick(2)
	inventory.details_scroll.scroll_vertical = 0
	await click(Vector2(636,809))
	check(inventory.selected == 0, "Native cell mouse click selects item")
	await click(Vector2(636,809),MOUSE_BUTTON_RIGHT)
	check(inventory.items[0].grid == 1 and inventory.item_at(0,Vector2i.ZERO) == -1, "Right-click transfers item and releases source cells")
	# Grid 3 is intentionally reserved for the real melee inventory. Exercise
	# the original sample drag and bounds behavior in the still-free 6x6 bag.
	check(inventory.can_place(16,4,Vector2i(2,1)), "Multi-cell pumpkin fits clear destination")
	check(inventory.move_item(16,4,Vector2i(2,1)), "Multi-cell item moves across containers")
	check(not inventory.move_item(16,4,Vector2i(5,5)), "Out-of-bounds move rejected")
	check(not inventory.move_item(16,0,Vector2i(1,0)), "Overlapping move rejected")
	check(inventory.items[16].cell == Vector2i(2,1), "Rejected movement leaves item unchanged")
	await drag(Vector2(876,929),Vector2(1712,818))
	check(inventory.items[19].grid == 4 and inventory.items[19].cell == Vector2i.ZERO, "Native mouse drag moves multi-cell axe")
	await drag(Vector2(1712,818),Vector2(2378,878))
	check(inventory.items[19].grid == 4 and inventory.items[19].cell == Vector2i.ZERO, "Native invalid drag rolls back without losing item")
	await tick(3)
	await capture("02-inventory-interaction")
	await click(Vector2(712,733))
	check(not inventory.details_panel.visible, "Details button hides attribute body")
	await click(Vector2(712,733))
	check(inventory.details_panel.visible, "Details button restores attribute body")
	await click(Vector2(712,690))
	check(inventory.selected_info.text.begins_with("ABILITIES"), "Abilities button opens action guide")
	inventory.set_field_state({"supplies":2,"battery":true,"powered":false})
	check(inventory.status_line.text.contains("实际物资 2/2") and inventory.status_line.text.contains("1/1"), "Field state reflected separately from reference sample statistics")
	await tap(KEY_TAB)
	check(not paused and not inventory.visible and field.player.input_enabled, "Tab closes inventory and restores player input")
	await tap(KEY_TAB)
	check(inventory.items[0].grid == 1, "Closing and reopening preserves inventory arrangement")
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
