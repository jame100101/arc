extends SceneTree
## Windowless integration: real scene, deliberate pickup fixture placement and
## synthesized keyboard/controller input. No forced transfer or campaign progress.
const MAPS := ["depot_yard", "floodway", "ridge_outpost"]
var checks := 0
var failures := 0
var transfers := 0
var at_contact := false
var item := {}
var map: Node
var player: PlayerController
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + label)
func tick(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
func interact(pressed: bool, pad: bool) -> void:
	if not pad:
		key(KEY_E, pressed)
		return
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_X
	event.pressed = pressed
	Input.parse_input_event(event)
func received(id: String) -> void:
	if id == item.get("id"):
		transfers += 1
		var motion: WeaponPickupMotion = player.get_node("Model").pickup_motion
		at_contact = motion.mode == "lift" and motion.contact_error < .035
func load_map(id: String) -> bool:
	var result := change_scene_to_file("res://scenes/maps/%s.tscn" % id)
	if result != OK: return false
	await scene_changed
	map = current_scene
	player = map.get_node("Player")
	map.interaction_committed.connect(received)
	transfers = 0
	at_contact = false
	item = {}
	var transform: Vector3 = player.global_position
	player.teleport(transform + Vector3.UP * .04, PI)
	for target in map.melee.targets:
		target.body.global_position = Vector3(100, 0, 100)
		target.point = Vector3(100, 0.35, 100)
		if target.weapon == "spear": item = target
	if item.is_empty(): return false
	await tick(42)
	var sk: Skeleton3D = player.get_node("Model").skeleton
	var ground: Vector3 = player.global_position + sk.global_basis * Vector3(0, 0, .65)
	ground.y = player.global_position.y
	item.body.global_position = ground
	item.point = ground + Vector3.UP * .35
	await tick(6)
	return map.get_ui_state().get("interaction_id") == item.id and map.get_ui_state().get("interaction_ready", false)
func run() -> void:
	for id: String in MAPS:
		if not await load_map(id):
			check(false, id + " fixture ready")
			continue
		check(map.get_ui_state().get("interaction_tap", false), id + " HUD uses tap")
		var pad := id == "ridge_outpost"
		interact(true, pad)
		await tick(2)
		interact(false, pad)
		await tick(8)
		check(not item.taken and transfers == 0 and map.get_ui_state().get("interaction_finishing_pickup", false),
			id + " release preserves reach animation without early ownership")
		# Move out of planted reach during the animation. Use original input,
		# no edits to ownership, reach checks or motion state.
		key(KEY_W, true)
		await tick(10)
		key(KEY_W, false)
		await tick(100)
		check(not item.taken and transfers == 0, id + " movement cancels pending pickup")
		if not await load_map(id):
			check(false, id + " re-entry fixture ready")
			continue
		interact(true, pad)
		await tick(2)
		interact(false, pad)
		await tick(8)
		key(KEY_TAB, true)
		await tick(3)
		key(KEY_TAB, false)
		await tick(3)
		check(paused and not item.taken, id + " opening inventory interrupts the pending pickup")
		key(KEY_TAB, true)
		await tick(3)
		key(KEY_TAB, false)
		await tick(116)
		check(not paused and transfers == 0 and not item.taken, id + " close inventory does not revive the canceled pickup")
		interact(true, pad)
		await tick(2)
		interact(false, pad)
		await tick(155)
		check(item.taken and transfers == 1 and at_contact and map.melee._find("spear") >= 0 and not Input.is_action_pressed("interact"),
			id + " one brief E/X input commits once at actual contact")
	if await load_map("depot_yard"):
		player.teleport(Vector3(-4, .04, 6.25), PI)
		await tick(30)
		check(map.get_ui_state().get("interaction_kind") == "depot_control" and not map.get_ui_state().get("interaction_tap", true),
			"depot power cabinet still advertises a hold")
		key(KEY_E, true)
		await tick(15)
		key(KEY_E, false)
		await tick(80)
		check(not map.powered, "short press does not power the gate")
		key(KEY_E, true)
		await tick(80)
		key(KEY_E, false)
		await tick(6)
		check(map.powered, "uninterrupted hold still powers the gate")
	else:
		check(false, "depot power fixture ready")
	print("SUMMARY %d/%d" % [checks - failures, checks])
	quit(1 if failures else 0)
