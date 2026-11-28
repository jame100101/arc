extends "res://tests/test_ridge_input.gd"
## Real M6 menu, pickup, ADS, shoulder input and two accepted LMB shots.
## No damage or campaign state injected. Movie Maker captures the live Master.
var marks: Dictionary = {}
var shot_events: Array[Dictionary] = []
var last_ammo := 24
var watching := false

func mark(label: String) -> void:
	var rig: CameraRig = player.get_node("CameraRig")
	var cam := rig.get_camera()
	var p := player.global_position
	var c := cam.global_position
	var lateral := (c - p).dot(Vector3(cos(rig.yaw), 0, -sin(rig.yaw)))
	marks[label] = {"frame": Engine.get_process_frames(), "physics": Engine.get_physics_frames(),
		"shoulder": rig.shoulder_side, "lateral": lateral, "player": [p.x, p.y, p.z], "camera": [c.x, c.y, c.z],
		"grounded": player.is_on_floor(), "aim": rig.is_focusing(), "ammo": mission.firearm.get_state().ammo}

func watch_ammo() -> void:
	while watching:
		await process_frame
		var ammo: int = int(mission.firearm.get_state().ammo)
		if ammo != last_ammo:
			mark("accepted_%d" % ammo)
			shot_events.append(marks["accepted_%d" % ammo])
			last_ammo = ammo

func shoot(expected: int, label: String) -> bool:
	mark(label + "_input")
	_mouse_edge(MOUSE_BUTTON_LEFT, true)
	await ticks(2)
	_mouse_edge(MOUSE_BUTTON_LEFT, false)
	await frames(21)
	mark(label + "_after")
	var accepted: Dictionary = marks.get("accepted_%d" % expected, {})
	return check(not accepted.is_empty() and int(marks[label + "_after"].ammo) == expected
		and bool(accepted.aim) and bool(accepted.grounded), label + " normal ADS press fired exactly once", accepted)

func run() -> void:
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "actual main menu opens"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not await _deploy() or not await _arm(): finish(); return
	if not check(int(mission.firearm.get_state().ammo) == 24, "24 starting rounds after ordinary pickup/equip"): finish(); return
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	await frames(18)
	mark("clip_start")
	if not check(float(marks.clip_start.lateral) > 0.3 and marks.clip_start.shoulder == 1.0,
		"right shoulder is default and lens is physically to the right", marks.clip_start): finish(); return
	watching = true
	watch_ammo.call_deferred()
	await frames(22)
	if not await shoot(23, "right"): finish(); return
	mark("q")
	await tap_key(KEY_Q)
	await frames(17)
	mark("left_settled")
	if not check(marks.left_settled.shoulder == -1.0 and float(marks.left_settled.lateral) < -0.3
		and marks.left_settled.player == marks.clip_start.player and marks.left_settled.aim,
		"Q moves lens across the same stationary grounded character while aimed", marks.left_settled): finish(); return
	await frames(12)
	if not await shoot(22, "left"): finish(); return
	await frames(16)
	mark("clip_end")
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	check(shot_events.size() == 2 and shot_events[0].shoulder == 1.0 and shot_events[1].shoulder == -1.0
		and shot_events[0].player == shot_events[1].player and _earlier(snapshot())
		and snapshot().get("receipts", {}).size() == 5, "two shots from the same grounded position; five prior receipts unchanged")
	watching = false
	await frames(2)
	finish()

func finish() -> void:
	watching = false
	for key: Key in keys.keys(): push_key(key, false)
	var f := FileAccess.open(output, FileAccess.WRITE)
	if f == null: quit(2); return
	f.store_string(JSON.stringify({"marks": marks, "shots": shot_events, "failures": failures, "steps": evidence}, "  "))
	f.close()
	print("RIDGE_SHOULDER|", evidence.size(), "|", failures.size())
	quit(0 if failures.is_empty() else 1)
