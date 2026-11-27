extends "res://tests/test_normal_sortie.gd"
## Compare a genuine Space press on the earliest supported Pine tick and a
## natural step off the authored Training deck. No position writes.
const DECK := "res://scenes/field_run.tscn"
var _timeline: Array[Dictionary] = []
var _takeoff: Array = []
var _landings: Array = []
var _pressed := false
var _first_ground := -1
var _trace := false
var _sampled := 0

func run() -> void:
	root.size = Vector2i(1280, 720)
	if mode in ["pine-early-jump", "pine-robot-early-jump"]:
		process_frame.connect(_watch)
		if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "actual front menu"):
			finish(); return
		campaign = root.get_node("ArcCampaign")
		if mode == "pine-robot-early-jump":
			if not check(await click(current_scene.character_buttons[0]) and snapshot().get("character_id") == "endoskeleton",
				"actual menu chooses the mechanical appearance"):
				finish(); return
		if not await deploy():
			finish(); return
		await ticks(105)
		check(_first_ground >= 0 and _pressed and _takeoff.size() == 1 and _landings.size() == 2,
			"first actionable ground tick accepts one actual jump and records both landings",
			{"first_ground":_first_ground, "takeoff":_takeoff, "landings":_landings})
		check(_timeline.any(func(r): return r.sm == "jump" and r.vy > 1.0)
			and _timeline.any(func(r): return r.sm == "ground" and r.land > 0.0 and r.i > 10),
			"jump ascent and later visible landing animation remain active")
	elif mode == "training-ledge":
		if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU)
			and await click(current_scene.find_child("Map_training",true,false))
			and await click(current_scene.start_button) and await wait_scene(DECK), "actual menu enters Training"):
			finish(); return
		mission=current_scene
		player=mission.get_node("Player")
		await ticks(26)
		if not await move_to(Vector3(0,0,3.0),"west wall approach",0.19) or not await move_to(Vector3(5.4,0,1.15),"real AccessStep start",0.19):
			finish(); return
		if not await move_to(Vector3(5.6,0,-3.4),"real upper deck",0.22):
			finish(); return
		if not check(player.global_position.y > 1.45 and player.is_on_floor(), "standing on the authored deck"):
			finish(); return
		_bind_player()
		if not await move_to(Vector3(2.8,0,-3.4),"walk past deck edge",0.22):
			finish(); return
		await ticks(45)
		check(_takeoff.is_empty() and _landings.size() == 1
			and _timeline.any(func(r): return r.controller == "AIR" and r.vy < -2.0)
			and _timeline.any(func(r): return r.sm == "air" and r.vy < -2.0)
			and _timeline.any(func(r): return r.sm == "ground" and r.land > 0.0),
			"ordinary walk-off still uses falling and landing animations without a jump",
			{"landings":_landings})
	else:
		check(false,"unexpected spawn regression mode")
	if not output.is_empty():
		var file := FileAccess.open(output + "-motion.json", FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"rows":_timeline,"jumps":_takeoff,"landings":_landings}))
			file.close()
	finish()

func _watch() -> void:
	if not is_instance_valid(current_scene) or current_scene.scene_file_path != FOREST or not current_scene.get("ready_for_play"):
		return
	if not _trace:
		player=current_scene.get_node("Player")
		_bind_player()
	if not _pressed and player.input_enabled and player.is_on_floor():
		_first_ground = _sampled
		_pressed = true
		push_key(KEY_SPACE,true)
	elif _pressed and _sampled > _first_ground + 2:
		push_key(KEY_SPACE,false)

func _bind_player() -> void:
	_trace = true
	player.jumped.connect(func(k): _takeoff.append([_sampled,k]))
	player.landed.connect(func(speed,sev): _landings.append([_sampled,speed,sev]))
	var a: CharacterAnimator = player.get_node("Model")
	a.skeleton.skeleton_updated.connect(_sample.bind(a))

func _sample(a: CharacterAnimator) -> void:
	var d: Dictionary = a.get_anim_debug()
	var cam: Camera3D = player.get_node("CameraRig").get_camera()
	_timeline.append({"i":_sampled, "controller":player.get_state_name(), "floor":player.is_on_floor(),
		"vy":player.velocity.y,"y":player.global_position.y,"sm":d.sm_node,"land":d.land_weight,
		"cam":[cam.global_position.x,cam.global_position.y,cam.global_position.z]})
	_sampled += 1
