extends SceneTree
## Actual menu buttons, physical keyboard InputEventKey and unchanged mission scenes.
## No teleport, direct objective method, emit_signal, save writes, or campaign mutator.
const MENU := "res://scenes/front_menu.tscn"
const FOREST := "res://scenes/maps/pine_forest.tscn"
const MOVE := [KEY_A, KEY_D, KEY_W, KEY_S]
var mode := "success"
var output := ""
var failures: Array[String] = []
var evidence: Array[Dictionary] = []
var campaign: Node
var mission: Node3D
var player: CharacterBody3D
var keys := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode = a.trim_prefix("--mode=")
		if a.begins_with("--evidence="): output = a.trim_prefix("--evidence=")
	run.call_deferred()

func check(condition: bool, description: String, detail: Dictionary = {}) -> bool:
	print("SORTIE|%s|%s|%s" % ["PASS" if condition else "FAIL", description, JSON.stringify(detail)])
	evidence.append({"pass": condition, "step": description, "detail": detail})
	if not condition: failures.append(description)
	return condition

func frames(n: int = 1) -> void:
	for i in n: await process_frame

func ticks(n: int = 1) -> void:
	for i in n:
		await physics_frame
		await process_frame

func push_key(code: Key, down: bool) -> void:
	if bool(keys.get(code, false)) == down: return
	keys[code] = down
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func tap_key(code: Key) -> void:
	push_key(code, true)
	await frames(3)
	push_key(code, false)
	await frames(4)

func click(control: Control) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree(): return false
	var p := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await frames(2)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(event)
		await frames(2)
	return true

func wait_scene(path: String) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 40000:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == path:
			if path != FOREST or bool(current_scene.get("ready_for_play")):
				await frames(5)
				return true
		await frames()
		if DisplayServer.get_name() == "headless": OS.delay_msec(5)
	return false

func select_forest() -> bool:
	var menu := current_scene
	if not check(await click(menu.find_child("Map_pine_forest", true, false)), "Forest button was visible for mouse input"): return false
	if not check(menu.selected == 1, "actual Forest menu button selected"): return false
	return check(await click(menu.start_button), "Start button was visible for mouse input")

func deploy() -> bool:
	if not await select_forest(): return false
	if not check(await wait_scene(FOREST), "actual async menu entry reached ready forest"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	return check(player.input_enabled and not paused, "new sortie accepts player input", {"spawn": str(player.global_position)})

func move_to(goal: Vector3, label: String, radius: float = 0.45) -> bool:
	for i in 520:
		var delta := goal - player.global_position
		delta.y = 0.0
		if delta.length() < radius: break
		var v: Vector3 = delta.rotated(Vector3.UP, -player.get_camera_yaw())
		push_key(KEY_A, v.x < -0.14)
		push_key(KEY_D, v.x > 0.14)
		push_key(KEY_W, v.z < -0.14)
		push_key(KEY_S, v.z > 0.14)
		await ticks()
	for k: Key in MOVE: push_key(k, false)
	await ticks(5)
	var got := Vector2(player.global_position.x, player.global_position.z)
	var want := Vector2(goal.x, goal.z)
	return check(got.distance_to(want) < radius + 0.25, "WASD reached " + label, {"point": str(player.global_position), "error": got.distance_to(want)})

func interact(id: String, hold: int = 2) -> bool:
	var before: Dictionary = mission.get_ui_state()
	if not check(before.get("interaction_id") == id and before.get("interaction_ready"), "actual prompt ready: " + id, {"prompt": before.get("interaction_id")}):
		return false
	push_key(KEY_E, true)
	await ticks(hold)
	push_key(KEY_E, false)
	await ticks(4)
	var after: Dictionary = mission.get_ui_state()
	return check((id.begins_with("supply") and mission.cargo == (1 if id == "supply_a" else 2))
		or (id == "battery" and mission.battery) or (id == "console" and mission.powered),
		"physical E committed " + id, {"cargo": mission.cargo, "battery": mission.battery, "powered": mission.powered, "status": after.get("status")})

func live_route() -> bool:
	for step: Array in [[Vector3(17.7,0,34), "supply_a"], [Vector3(17.2,0,31), "battery"],
		[Vector3(17.8,0,27.7), "supply_b"], [Vector3(21.4,0,19.5), "console", 88]]:
		if not await move_to(step[0],step[1]) or not await interact(step[1], int(step[2]) if step.size() == 3 else 2):
			return false
		if "--check-field-items" in OS.get_cmdline_user_args():
			if step[1] == "supply_a":
				await check_field_item("supply_a", "物资 A", "物资箱 A", "")
			elif step[1] == "supply_b":
				await check_field_item("supply_b", "物资 B", "物资箱 B", "")
				await check_field_item("battery", "电池", "电池", "接入供电控制台后消耗。")
	if not await move_to(mission.EXIT_CENTER, "extraction", 0.65): return false
	if mode == "grounded":
		if not await interrupt_exit_dwell_with_jump(): return false
	await ticks(260)
	return check(mission.completed and mission.extraction >= 1.0, "physical presence completed extraction without forced state",
		{"cargo": mission.cargo, "powered": mission.powered, "countdown": mission.extraction, "status": mission.get_ui_state().get("status")})

func interrupt_exit_dwell_with_jump(half_width := 2.4, height := 0.6) -> bool:
	# Commit no state: ordinary keyboard input at the last grounded tick, at
	# the center of the real exit, where a low rising player is still in bounds.
	var dwell_frames := int(round(60.0 * mission.EXTRACT_SECONDS))
	var near_end := 1.0 - 1.0 / (2.0 * dwell_frames)
	for i in dwell_frames:
		if mission.extraction >= near_end or paused: break
		await ticks()
	var p := player.global_position
	var progress: float = mission.extraction
	if not check(player.is_on_floor() and progress >= near_end and progress < 1.0,
		"normal exit dwell one tick short of completion", {"progress":progress,"p":str(p)}): return false
	push_key(KEY_SPACE, true)
	await ticks()
	push_key(KEY_SPACE, false)
	var jumped := not player.is_on_floor()
	var delta: Vector3 = player.global_position - mission.EXIT_CENTER
	if not check(jumped and absf(delta.x) <= half_width and absf(delta.z) <= half_width and absf(delta.y) < height,
		"actual Space jump is airborne while still within exit bounds",
		{"point":str(player.global_position),"delta":str(delta)}): return false
	if not check(not mission.completed and mission.extraction == 0.0 and campaign.get("receipt").is_empty()
		and not snapshot().get("active", {}).get("extraction_confirmed", false),
		"airborne interruption resets dwell before confirming or rewarding",
		{"progress":mission.extraction,"receipt":campaign.get("receipt"),"outcome":campaign.current_outcome()}): return false
	var frames_airborne := 0
	while not player.is_on_floor() and frames_airborne < 100:
		if mission.extraction != 0.0 or mission.completed:
			return check(false, "remaining airborne frames cannot count toward dwell")
		frames_airborne += 1
		await ticks()
	if not check(frames_airborne > 3 and player.is_on_floor() and mission.extraction < 0.02,
		"continued flight gives no dwell and landing starts from zero", {"airborne":frames_airborne}): return false
	await ticks(dwell_frames - 20)
	return check(mission.extraction > 0.85 and not mission.completed and campaign.get("receipt").is_empty(),
		"landing requires a new full dwell before settlement", {"progress":mission.extraction})


func get_button_named(n: String) -> Button:
	for node in current_scene.find_children(n, "Button", true, false):
		if node.is_visible_in_tree(): return node
	return null

func find_settlement_return() -> Button:
	var named := get_button_named("CampaignReturn")
	if named != null: return named
	var hud := current_scene.get_node_or_null("HUD")
	if hud == null or hud.get("_menu") != "settlement": return null
	for node in hud.find_children("*", "Button", true, false):
		if node.text == "返回主菜单" and node.is_visible_in_tree() and not node.is_queued_for_deletion(): return node
	return null

func return_after_settlement() -> bool:
	var button: Button
	for i in 15:
		button = find_settlement_return()
		if button != null: break
		await frames()
	var diagnostic := {"hud_menu": str(current_scene.get_node("HUD").get("_menu")), "paused": paused, "name": str(button.name) if button else ""}
	if not check(button != null and button.name == "CampaignReturn", "stable unique settlement Return control", diagnostic): return false
	if not check(await click(button), "actual visible settlement Return button", diagnostic): return false
	return check(await wait_scene(MENU) and not paused, "settlement returns to unlocked main menu")

func abandon() -> bool:
	await tap_key(KEY_ESCAPE)
	if not check(paused, "Escape opened actual pause menu"): return false
	var button: Button
	for node in current_scene.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.text.contains("返回主菜单"):
			button = node
			break
	if not check(await click(button), "actual pause Return button clicked"): return false
	# New UI may show a real settlement panel here; accept it only by actual button.
	for i in 12:
		var back := get_button_named("CampaignReturn")
		if back != null and current_scene.scene_file_path != MENU:
			if not check(await click(back), "actual abandon settlement Return clicked"): return false
			break
		if is_instance_valid(current_scene) and current_scene.scene_file_path == MENU: break
		await frames()
	return check(await wait_scene(MENU) and not paused, "abandon returned to unlocked main menu")

func pause_redeploy() -> bool:
	var original: String = str(snapshot().get("active", {}).get("id", ""))
	await tap_key(KEY_ESCAPE)
	if not check(paused, "Escape opened pause before in-place redeploy"): return false
	var button: Button
	for node in current_scene.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.text.contains("重新部署"):
			button = node
			break
	if not check(await click(button), "actual pause Redeploy button clicked"): return false
	await ticks(8)
	var active: String = str(snapshot().get("active", {}).get("id", ""))
	var prior: Dictionary = snapshot().get("receipts", {}).get(original, {})
	return check(not paused and mission == current_scene and player.input_enabled
		and mission.get_node("HUD").get("_menu") == "" and bool(mission.get_player_stats().alive)
		and not active.is_empty() and active != original and prior.get("outcome") == "abandoned"
		and prior.get("rewards", {}).is_empty(),
		"in-place redeploy abandons the old sortie and resumes live new one without stale modal",
		{"from": original, "to": active, "paused": paused, "prior": prior})

func _mouse_edge(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	Input.parse_input_event(event)

func recon_encounter() -> bool:
	var guard: Node3D = mission.get_node_or_null("PineReconGuard")
	if not check(guard != null and guard == mission.recon_guard, "normal forest deployment owns live recon guard"): return false
	var firearm: Node3D = mission.firearm
	var prompt: Dictionary = mission.get_ui_state()
	if not check(prompt.get("interaction_id") == "rifle", "actual rifle pickup prompt at spawn", {"prompt":prompt.get("interaction_id")}): return false
	await tap_key(KEY_E)
	if not check(firearm.owns_rifle(), "normal E pickup put rifle in inventory"): return false
	await tap_key(KEY_5)
	if not check(bool(firearm.get_state().equipped), "normal 5 key equipped rifle"): return false
	for step: Array in [[Vector3(17.7,0,34), "supply_a"], [Vector3(17.2,0,31), "battery"],
		[Vector3(17.8,0,27.7), "supply_b"], [Vector3(21.4,0,19.5), "console", 88]]:
		if not await move_to(step[0], "recon approach " + step[1]) or not await interact(step[1], int(step[2]) if step.size()==3 else 2): return false
	for stop: Vector3 in [Vector3(21.3,0,21),Vector3(24.7,0,22),Vector3(25.6,0,23.6)]:
		if not await move_to(stop, "recon approach " + str(stop)): return false
	var before: int = int(mission.get_player_stats().health)
	for i in 470:
		await ticks()
		if int(mission.get_player_stats().health) < before: break
	if not check(int(mission.get_player_stats().health) < before and guard.landed_pulses > 0,
		"guard senses and strikes through real FieldVitals", {"before":before,"after":mission.get_player_stats().health,"guard":str(guard.global_position),"state":guard.current_state()}): return false
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for shot in 8:
		for i in 18:
			# Headless display cannot capture relative pointer input. Use the project's
			# existing scripted camera seam; firing itself follows raw mouse events.
			var aim := (guard.global_position + Vector3.UP * 0.88 - camera.global_position).normalized()
			var target_yaw := atan2(-aim.x, -aim.z)
			rig.add_look(clampf(wrapf(target_yaw - rig.yaw,-PI,PI),-0.28,0.28),
				clampf(asin(aim.y) - rig.pitch,-0.22,0.22))
			await ticks()
		_mouse_edge(MOUSE_BUTTON_LEFT, true)
		await ticks(9)
		_mouse_edge(MOUSE_BUTTON_LEFT, false)
		await ticks(15)
		if guard.current_state() == guard.Brain.State.DEAD: break
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	var fired: Dictionary = firearm.get_state()
	return check(int(fired.shots) >= 2 and int(fired.hits) >= 2 and guard.accepted_hits == 2
		and guard.current_state() == guard.Brain.State.DEAD and firearm.last_hit.get("collider") == guard,
		"raw LMB fired actual rifle rays into the guard and stopped it", {"shots":fired.shots,"hits":fired.hits,"ammo":fired.ammo,"accepted":guard.accepted_hits,"guard":str(guard.global_position),"player":str(player.global_position),"state":guard.current_state(),"last_collider":str(firearm.last_hit.get("collider"))})

func snapshot() -> Dictionary:
	return campaign.call("snapshot") if is_instance_valid(campaign) else {}

func check_profile(expected_outcome: String, expected_receipts: int) -> bool:
	var s := snapshot()
	var receipts: Variant = s.get("receipts", [])
	var stash: Variant = s.get("stash", {})
	var completed: Variant = s.get("completed_missions", [])
	var receipt: Dictionary = campaign.get("receipt")
	var count := int(stash.get("pine_recovery_token", 0)) if stash is Dictionary else -1
	return check(receipt.get("outcome") == expected_outcome and receipts.size() == expected_receipts
		and s.get("active",{}).is_empty() and count == 1 and "pine_recovery" in completed,
		"profile proves idempotent " + expected_outcome,
		{"expected_receipts": expected_receipts, "token_count": count, "active": s.get("active"), "receipt": receipt, "all_receipts": receipts})

func simulated_lethal_hit() -> bool:
	var vitals := mission.get_node("FieldVitals")
	var before: Dictionary = vitals.call("get_state")
	# Explicit authority simulation: reach the actual game damage handler;
	# this is not a claimed autonomous enemy encounter or input-origin hit.
	var applied: int = vitals.call("apply_combat_damage", int(before["health"]))
	await frames(9)
	var after: Dictionary = vitals.call("get_state")
	return check(bool(before["alive"]) and not bool(after["alive"]) and applied > 0 and not player.input_enabled,
		"simulated lethal event through the production FieldVitals API", {"damage": applied, "before": before["health"], "after": after["health"]})

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	if not output.is_empty():
		var f := FileAccess.open(output, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"mode": mode, "failures": failures, "steps": evidence,
				"method": "actual production scene/control tree; synthetic InputEventMouseButton/Key; no teleport or forced success; verify_failure only calls production FieldVitals damage API; verify_recon uses scripted camera aim and raw fire/movement"}, "  "))
			f.close()
	print("SORTIE_RESULT|%d steps|%d failures" % [evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if mode != "baseline" and not check(is_instance_valid(campaign), "campaign singleton available"):
		finish(); return
	match mode:
		"baseline":
			if await deploy(): await live_route()
		"success", "grounded":
			if await deploy() and await live_route():
				check_profile("extracted", 1)
				await return_after_settlement()
		"verify":
			check_profile("extracted", 1)
			if await deploy():
				check(not snapshot().get("active",{}).is_empty(), "fresh process can start a new persistent sortie")
				if await abandon(): check_profile("abandoned", 2)
		"verify_abandon":
			check_profile("abandoned", 2)
		"verify_replay":
			check_profile("abandoned", 2)
			if await deploy() and await live_route():
				check_profile("extracted", 3)
				await return_after_settlement()
		"verify_failure":
			check_profile("extracted", 3)
			if await deploy() and await simulated_lethal_hit():
				check_profile("failed", 4)
				check(campaign.get("receipt").get("rewards", {}).is_empty(), "simulated death grants no payout")
				if await return_after_settlement() and await deploy():
					check(not snapshot().get("active", {}).is_empty() and mission.get_node("FieldVitals").get_state()["alive"], "actual menu redeploy after failure starts with live player and new sortie")
					if await abandon(): check_profile("abandoned", 5)
		"verify_recon":
			if await deploy(): await recon_encounter()
		"atomic-redeploy":
			if await deploy(): await probe_atomic_redeploy()
		"verify_restart":
			check_profile("abandoned", 5)
			if await deploy() and await pause_redeploy() and await abandon():
				check_profile("abandoned", 7)
		_:
			check(false, "unknown mode " + mode)
	finish()

## Optional live footer check used by route regressions without changing inputs
## in the original modes. Actual Tab opens/closes the live Backpack.
func check_live_backpack(expected: String, label: String) -> void:
	if not "--check-backpack-footer" in OS.get_cmdline_user_args(): return
	var hud := mission.get_node("HUD")
	var inv: Control = hud.get("_inventory")
	var before := snapshot()
	await tap_key(KEY_TAB)
	var footer: Label = inv.get("status_line")
	var copy := footer.text
	var measured := footer.get_theme_font("font").get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1,
		footer.get_theme_font_size("font_size")).x
	check(paused and hud.get("_menu")=="inventory" and inv.visible and copy.contains(expected)
		and not copy.contains("实际物资") and not copy.contains("电池") and measured <= footer.size.x,
		label + " actual backpack footer follows mission, without invented cargo or overflow",
		{"text":copy,"expected":expected,"measured":measured,"width":footer.size.x})
	await tap_key(KEY_TAB)
	check(not inv.visible and not paused and player.input_enabled and before == snapshot(),
		label + " backpack roundtrip resumes the same unpaid sortie")

## Actual Tab and clicked grid cell, then read production card and details controls.
func check_field_item(id: String, short_title: String, long_title: String, instruction: String) -> void:
	if not "--check-field-items" in OS.get_cmdline_user_args(): return
	var hud := mission.get_node("HUD")
	var inv: Control = hud.get("_inventory")
	var before := snapshot()
	await tap_key(KEY_TAB)
	var index: int = inv.field_item_index(id)
	var cell: Button
	var title: Label
	if index >= 0:
		var item: Dictionary = inv.items[index]
		var pos: Vector2 = inv.grids[item.grid].origin + Vector2(item.cell) * inv.CELL
		for art: Control in inv.art_nodes:
			if not art.is_queued_for_deletion() and art.position == pos:
				for child in art.get_children():
					if child is Label: title = child
		cell = inv.find_child("Cell_%d_%d_%d" % [item.grid,item.cell.x,item.cell.y], true, false)
	var card := title.text if title != null else ""
	var width := title.get_theme_font("font").get_string_size(card, HORIZONTAL_ALIGNMENT_LEFT, -1,
		title.get_theme_font_size("font_size")).x if title != null else 0.0
	check(paused and inv.visible and card == short_title and width <= title.size.x,
		id + " live slot uses the actual item label within existing width", {"card":card,"width":width})
	var clicked := await click(cell)
	var details: String = inv.selected_info.text
	check(clicked and index >= 0 and int(inv.selected) == index and details.begins_with(long_title + "\n\n")
		and details.contains("任务物品 · 本次实际拾取。")
		and (details.contains(instruction) if not instruction.is_empty() else not details.contains("电池")),
		id + " actual click gives that item's own instructions", {"details":details})
	await tap_key(KEY_TAB)
	check(not inv.visible and not paused and before == snapshot(), id + " inspection preserves active sortie")

class BlockReplacementOnce extends RefCounted:
	var inner: RefCounted
	var original_id := ""
	var attempts := 0
	var result := OK
	func write_profile(doc: Dictionary) -> Error:
		var active: Dictionary = doc.get("active", {})
		if attempts > 0 or active.is_empty() or active.get("id") == original_id:
			return inner.write_profile(doc)
		var blocked := ProjectSettings.globalize_path("user://arc_campaign_v1.json.tmp")
		if DirAccess.make_dir_absolute(blocked) != OK: return ERR_CANT_CREATE
		attempts += 1
		result = inner.write_profile(doc)
		DirAccess.remove_absolute(blocked)
		return result

func probe_atomic_redeploy() -> void:
	if not await move_to(Vector3(17.7,0,34), "supply before redeploy") or not await interact("supply_a"): return
	var prior := snapshot()
	var originals := [FileAccess.get_sha256("user://arc_campaign_v1.json"), FileAccess.get_sha256("user://arc_campaign_v1.json.bak")]
	var old_id: String = prior.active.id
	var pos := player.global_position
	var proxy := BlockReplacementOnce.new()
	var service: RefCounted = campaign.get("_service")
	proxy.inner = service.get("_store")
	proxy.original_id = old_id
	service.set("_store", proxy)
	await tap_key(KEY_ESCAPE)
	var restart: Button
	for b in mission.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.text.contains("重新部署"): restart = b; break
	if not check(paused and await click(restart), "real pause Redeploy clicked"): return
	if not check(proxy.attempts == 1 and proxy.result == ERR_CANT_CREATE, "only the attempted replacement write failed"):
		return
	var after := snapshot()
	var hashes := [FileAccess.get_sha256("user://arc_campaign_v1.json"), FileAccess.get_sha256("user://arc_campaign_v1.json.bak")]
	var hud: Node = mission.get_node("HUD")
	if not check(after == prior and originals == hashes and paused and hud.get("_menu") == "pause"
		and player.global_position == pos and mission.cargo == 1 and hud.get("_redeploy_error") == true,
		"failed replacement leaves old sortie, backed-up bytes and live progress on the pause screen",
		{"active":after.get("active"),"receipts":after.get("receipts"),"menu":hud.get("_menu")}): return
	var resume: Button
	for b in mission.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.text.contains("返回行动"): resume = b; break
	if not check(await click(resume) and not paused and player.input_enabled and snapshot() == prior and mission.cargo == 1,
		"ordinary Resume keeps the original live sortie after a blocked redeploy"): return
	await tap_key(KEY_ESCAPE)
	restart = null
	for b in mission.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and b.text.contains("重新部署"): restart = b; break
	if not check(await click(restart), "retry through the same real Redeploy control"): return
	await ticks(12)
	var replaced := snapshot()
	var receipt: Dictionary = replaced.get("receipts", {}).get(old_id, {})
	var fresh: Dictionary = replaced.get("active", {})
	if not check(not paused and player.input_enabled and mission.cargo == 0 and mission.battery == false
		and fresh.get("id") == "sortie-2" and fresh.get("interactions",[]).is_empty()
		and replaced.receipts.size() == 1 and receipt.get("outcome") == "abandoned" and receipt.get("rewards",{}).is_empty()
		and int(replaced.generation) == int(prior.generation)+1,
		"retry commits old unpaid abandon and fresh physical restart in one write",
		{"active":fresh,"receipts":replaced.get("receipts"),"generation":replaced.get("generation")}): return
	if not await abandon(): return
	var final := snapshot()
	var second: Dictionary = final.get("receipts", {}).get("sortie-2", {})
	check(final.get("active", {}).is_empty() and final.get("stash", {}).is_empty()
		and final.get("receipts", {}).size() == 2 and final.receipts.get(old_id) == receipt
		and second.get("outcome") == "abandoned" and second.get("rewards", {}).is_empty(),
		"normal return preserves two unpaid receipts without duplication")
