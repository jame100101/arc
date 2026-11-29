extends "res://tests/test_normal_sortie.gd"
## Ordinary Training spawn and synthetic keyboard only. Side camera is diagnostic presentation.
var scene: Node3D
var p: Node3D
var model: Node3D
var camera: Camera3D
var tick_id := 0
var entry := -1
var exit_frame := -1
var rows: Array[Dictionary] = []
var stage := "approach"
var shots := OS.get_environment("ARC_MANTLE_SHOTS")
var angle := OS.get_environment("ARC_MANTLE_SIDE")
var side := angle == "1" or angle == "2"
var living_render := false
var movie := OS.get_environment("ARC_MANTLE_MOVIE") == "1"
var robot := OS.get_environment("ARC_MANTLE_ROBOT") == "1"
const APPEARANCE := preload("res://scripts/player/appearance_catalog.gd")
var shot_index := 0

func _initialize() -> void:
	run.call_deferred()

func press(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)

func sample(n: int) -> void:
	for i in n:
		await process_frame
		tick_id += 1
		var pose: String = p.get_state_name()
		if pose == "MANTLE" and entry < 0:
			entry = tick_id
			print("ENTRY|",tick_id,"|",p.position)
		if entry >= 0 and pose != "MANTLE" and exit_frame < 0:
			exit_frame = tick_id
		if stage != "record": continue
		if side and living_render:
			camera.look_at(Vector3(8.7, 1.95 if angle == "2" else 1.58, -3.02))
		if living_render and not movie and tick_id % 2 == 0:
			RenderingServer.force_draw()
			var img := root.get_texture().get_image()
			if img.save_png("%s/%04d.png" % [shots, shot_index]) != OK:
				push_error("Cannot save capture")
				quit(3)
				return
			shot_index += 1
		var h: Vector3 = model.get_final_bone_world("Head")
		var neck: Vector3 = model.get_final_bone_world("neck_01")
		var l: Vector3 = model.get_final_bone_world("hand_l")
		var r: Vector3 = model.get_final_bone_world("hand_r")
		rows.append({"frame":tick_id,"state":pose,"anim":model.anim_state,"left_head":l.distance_to(h),"right_head":r.distance_to(h),"left_neck":l.distance_to(neck),"right_neck":r.distance_to(neck),"pos":p.position,"contact":model.hand_contact.duplicate(),"shot":shot_index-1 if living_render and tick_id%2==0 else -1})

func until_coord(key: Key, axis: int, goal: float, gt: bool) -> bool:
	press(key,true)
	var ok := false
	for i in 290:
		await sample(1)
		var value: float = p.position[axis]
		if (value >= goal if gt else value <= goal):
			ok = true
			break
	press(key,false)
	await sample(14)
	print("LEG|", OS.get_keycode_string(key),"|",p.position,"|",ok)
	return ok

func run() -> void:
	living_render = DisplayServer.get_name() != "headless"
	if living_render and not movie: RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu"):
		finish(); return
	campaign = root.get_node("ArcCampaign")
	var menu := current_scene
	if robot and not check(await click(menu.character_buttons[0]), "actual mechanical character button"):
		finish(); return
	if not check(campaign.snapshot().get("character_id") == (APPEARANCE.ROBOT if robot else APPEARANCE.HUMAN), "role from ordinary isolated profile"):
		finish(); return
	if not check(menu.entries[menu.selected].get("id") == "training" and await click(menu.start_button)
		and await wait_scene("res://scenes/field_run.tscn"), "actual training menu Start"):
		finish(); return
	scene = current_scene
	p = scene.get_node("Player")
	model = p.get_node("Model")
	await frames(24)
	if not check((model.skeleton.get_node_or_null("RobotShell") != null) == robot, "visible field role matches lobby"):
		finish(); return
	await sample(1)
	if not await until_coord(KEY_W,2,3.55,false) or not await until_coord(KEY_D,0,float(OS.get_environment("ARC_MANTLE_X")) if OS.has_environment("ARC_MANTLE_X") else 8.27,true) or not await until_coord(KEY_W,2,-0.79,false):
		quit(2)
		return
	if side:
		camera = Camera3D.new()
		scene.add_child(camera)
		camera.position = Vector3(4.15,2.95,-0.86) if angle == "2" else Vector3(12.2,2.65,-1.35)
		camera.fov = 46.0
		camera.make_current()
	if model.skeleton.find_bone("neck_01") < 0 or model.skeleton.find_bone("Head") < 0:
		push_error("Training head/neck bone unavailable")
		quit(2)
		return
	stage = "record"
	await sample(16)
	press(KEY_W,true)
	await sample(16)
	press(KEY_SPACE,true)
	await sample(6)
	press(KEY_SPACE,false)
	await sample(60)
	press(KEY_W,false)
	await sample(25)
	var ok: bool = failures.is_empty() and entry>=0 and exit_frame>entry and p.get_state_name()=="GROUND" and p.position.y>1.45
	var file := FileAccess.open(shots+"/timeline.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"driver":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"entry":entry,"exit":exit_frame,"frames":rows,"shot_index":shot_index,"pass":ok,"side_fixture":side,"angle":angle,"robot":robot,"movie":movie,"checks":evidence}))
	print("MANTLE|",ok,"|entry ",entry,"|exit ",exit_frame,"|end ",p.position)
	quit(0 if ok else 3)
