extends "res://tests/test_normal_sortie.gd"
## Optional ordinary Training route; reads real rig contacts. Look helper only.
const TRAIN := "res://scenes/field_run.tscn"
const SAVE := "user://arc_campaign_v1.json"
var destination := ""
var frame_count := 0
var samples: Array[Dictionary] = []
var melee: Node
var striker: Node3D
var vitals: FieldVitals
var hud: Node
var block_events: Array[Dictionary] = []
var right_held := false

func observed(e: Dictionary) -> void:
	if e.get("event") == "blocked":
		block_events.append(e.duplicate())

func guard(down: bool) -> void:
	right_held = down
	_mouse_edge(MOUSE_BUTTON_RIGHT, down)

func finish() -> void:
	if right_held: guard(false)
	for k: Key in keys.keys(): push_key(k,false)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"steps":evidence,"failures":failures,
				"rendered":not destination.is_empty(),"samples":samples,"blocks":block_events,
				"physics_hz": Engine.physics_ticks_per_second, "sample_fps":15}, "  "))
	print("SHIELD_CONTACT_RESULT|%d steps|%d failures" % [evidence.size(),failures.size()])
	quit(0 if failures.is_empty() else 1)

func face(point: Vector3) -> void:
	var rig := player.get_node("CameraRig") as CameraRig
	var delta := point - player.global_position
	var angle := atan2(-delta.x,-delta.z)
	for i in 14:
		rig.add_look(clampf(wrapf(angle-rig.yaw,-PI,PI),-.3,.3),0)
		await ticks()
	await ticks(10)

func sample() -> bool:
	await ticks()
	frame_count += 1
	if frame_count % 4 != 0: return true
	var name := "%04d.png" % (samples.size()+1)
	if not destination.is_empty():
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame == null or frame.get_size() != Vector2i(1280,720) or frame.save_png(destination.path_join(name)) != OK:
			return check(false, "actual frame could not be saved", {"name":name})
	samples.append({"name":name,"step":frame_count,"health":vitals.health,"phase":melee.phase,
		"blocked":block_events.size(),"toast":hud.get("_toast"),"guard":right_held})
	return true

func run() -> void:
	root.size = Vector2i(1280,720)
	destination = OS.get_environment("ARC_TRAIN_SHIELD_FRAMES")
	if not check(OS.get_environment("ARC_TRAIN_SHIELD_ISOLATED")=="1" and not FileAccess.file_exists(SAVE)
			and not FileAccess.file_exists(SAVE+".bak")
			and (destination.is_empty() or (DisplayServer.get_name()=="X11" and
				DirAccess.dir_exists_absolute(destination) and DirAccess.get_files_at(destination).is_empty())),
			"isolated fresh Training profile with valid capture destination"):
		finish(); return
	if not check(change_scene_to_file(MENU)==OK and await wait_scene(MENU),"normal lobby"):
		finish(); return
	if not check(await click(current_scene.find_child("Map_training",true,false))
			and await click(current_scene.start_button) and await wait_scene(TRAIN),
			"normal Training selection and deploy"):
		finish(); return
	mission=current_scene
	player=mission.get_node("Player")
	melee=mission.get("melee")
	vitals=mission.get_node("FieldVitals")
	hud=mission.get_node("HUD")
	await ticks(18)
	if not await move_to(Vector3(-11.3,0,13.45),"shield rack lane",.13):
		finish(); return
	var shield := melee.get_node("weapon_shield") as Node3D
	await face(shield.global_position)
	push_key(KEY_W,true)
	for i in 60:
		if player.global_position.distance_to(shield.global_position) < .84: break
		await ticks()
	push_key(KEY_W,false)
	await ticks(19)
	var prompt: Dictionary=mission.get_ui_state()
	if not check(prompt.get("interaction_id")=="weapon_shield" and prompt.get("interaction_ready"),
			"normal authored shield pickup prompt", {"id":prompt.get("interaction_id"),"position":str(player.global_position)}):
		finish(); return
	push_key(KEY_E,true)
	await ticks(90)
	push_key(KEY_E,false)
	for i in 170:
		if melee._find("shield") >= 0 and melee.off_hand=="shield": break
		await ticks()
	if not check(melee._find("shield")>=0 and melee.off_hand=="shield" and melee.main_hand=="",
			"ordinary hold E equips the one shield", {"off_hand":melee.off_hand,"main_hand":melee.main_hand}):
		finish(); return
	if not await move_to(Vector3(7.5,0,12.1),"guard range entrance",.13) or not await move_to(Vector3(7.5,0,13.65),"club contact lane",.13):
		finish(); return
	striker=melee.training_targets[1]
	await face(striker.global_position)
	await ticks(15)
	var initial: int=vitals.health
	if not check(initial==vitals.max_health and player.is_on_floor() and not striker.armed,
			"grounded full-health player at real unarmed rig", {"position":str(player.global_position)}):
		finish(); return
	melee.combat_event.connect(observed)
	guard(true)
	await ticks(12)
	if not check(melee.phase=="block" and Input.is_action_pressed("aim"),"normal held RMB raises guard"):
		finish(); return
	await tap_key(KEY_T)
	if not check(striker.armed,"normal T starts real club cycle"):
		finish(); return
	for i in 64: await ticks()
	var before: float=vitals.energy
	for i in 100:
		if not await sample(): finish(); return
		if not block_events.is_empty(): break
	if not check(block_events.size()==1 and block_events[0].get("incoming")==100
			and block_events[0].get("absorbed")==100 and block_events[0].get("shield")
			and vitals.health==initial and vitals.energy<=before-25.0,
			"real shield blocks the club contact: zero damage, energy spent",
			{"health":vitals.health,"events":block_events.size(),"energy_change":before-vitals.energy,
				"facing":str(player.get_facing_forward()),"where":str(player.global_position)}):
		finish(); return
	if not check(hud.get("_toast")=="格挡 · 吸收 100 / 100","existing guard feedback shown"):
		finish(); return
	for i in 22:
		if not await sample(): finish(); return
	guard(false)
	for i in 170:
		if not await sample(): finish(); return
		if vitals.health < initial: break
	var hurt := vitals.health
	check(hurt==initial-100 and block_events.size()==1 and melee.phase=="idle",
		"release lowers guard; next actual contact costs 100 health, no extra block",
		{"health":hurt,"blocks":block_events.size(),"phase":melee.phase})
	check(hud.get("_toast")=="训练命中 · -100","existing unguarded feedback shown")
	for i in 24:
		if not await sample(): finish(); return
	await tap_key(KEY_T)
	check(not striker.armed and vitals.health==hurt and not FileAccess.file_exists(SAVE)
		and not FileAccess.file_exists(SAVE+".bak"),
		"normal T stops the rig, Training does not write campaign saves")
	finish()
