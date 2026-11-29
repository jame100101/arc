extends "res://tests/test_normal_sortie.gd"
## Ordinary Training entry. Uses real menu, keyboard and LMB events, allowing reads only.
const TRAIN := "res://scenes/field_run.tscn"
var attacks: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var samples: Array[Dictionary] = []
var sword: Node3D
var destination := ""
var fps := 60
var rendered := false

func observe(ev: Dictionary) -> void:
	if ev.get("event") == "attack_started": attacks.append(ev.duplicate())
	if ev.get("event") == "hit": hits.append(ev.duplicate())

func reject() -> void:
	for k in MOVE: push_key(k,false)
	var f := FileAccess.open(output, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"steps":evidence,"failures":failures,"fps":fps,"rendered":rendered,"samples":samples,"attack_ids":attacks.map(func(e):return e.get("attack_id")),"hit_ids":hits.map(func(e):return e.get("attack_id")),"physics_rate":Engine.physics_ticks_per_second},"  "))
	quit(0 if failures.is_empty() else 1)

func aim_camera(point: Vector3) -> void:
	var rig := player.get_node("CameraRig") as CameraRig
	var delta := point-player.global_position
	var angle := atan2(-delta.x,-delta.z)
	for i in 14:
		rig.add_look(clampf(wrapf(angle-rig.yaw,-PI,PI),-.3,.3),0)
		await ticks()
	await ticks(8)

func run() -> void:
	destination = OS.get_environment("ARC_TRAIN_SHOTS")
	fps = int(OS.get_environment("ARC_TRAIN_FPS"))
	rendered = DisplayServer.get_name() != "headless"
	if rendered: RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu"): reject(); return
	if not check(await click(current_scene.find_child("Map_training",true,false)), "normal Training selection") or not check(await click(current_scene.start_button), "normal deploy") or not check(await wait_scene(TRAIN), "stock Training loaded"): reject(); return
	mission = current_scene
	player = mission.get_node("Player")
	sword = mission.melee
	await ticks(10)
	if not await move_to(Vector3(-2,0,13.45),"rack lane",.12): reject(); return
	var item: Node3D = sword.get_node("weapon_sword")
	await aim_camera(item.global_position)
	push_key(KEY_W,true)
	for i in 55:
		if player.global_position.distance_to(item.global_position) < .84: break
		await ticks()
	push_key(KEY_W,false)
	await ticks(19)
	var prompt: Dictionary = mission.get_ui_state()
	var sk := player.get_node("Model").skeleton as Skeleton3D
	if not check(prompt.get("interaction_id")=="weapon_sword" and prompt.get("interaction_ready"),"real sword prompt",{"prompt":prompt.get("interaction_id"),"facing":str(player.get_facing_forward()),"local":str(sk.global_transform.affine_inverse()*item.global_position),"speed":player.get_horizontal_speed()}): reject(); return
	push_key(KEY_E,true)
	await ticks(90)
	push_key(KEY_E,false)
	await ticks(4)
	for i in 200:
		if sword._find("sword") >= 0: break
		await ticks()
	if not check(sword._find("sword")>=0,"normal Training E hold owns sword"): reject(); return
	await tap_key(KEY_1)
	await ticks(45)
	if not check(sword.main_hand=="sword" and not sword.two_handed and not sword.dual_wield,"normal 1 equips single sword"): reject(); return
	if not await move_to(Vector3(3.20,0,12.0),"range approach",.14) or not await move_to(Vector3(3.20,0,13.70),"marked range lane",.13): reject(); return
	await ticks(18)
	var target: Node3D = sword.training_targets[0]
	var rig := player.get_node("CameraRig") as CameraRig
	var angle := PI
	for i in 14:
		rig.add_look(clampf(wrapf(angle-rig.yaw,-PI,PI),-.3,.3),0)
		await ticks()
	await ticks(18)
	sword.combat_event.connect(observe)
	var zero := Engine.get_physics_frames()
	for frame in int(fps*2):
		if frame in [3,3+int(fps*.2)]:
			_mouse_edge(MOUSE_BUTTON_LEFT,true)
			_mouse_edge(MOUSE_BUTTON_LEFT,false)
		await process_frame
		var r:Dictionary = sword.get_state()
		samples.append({"frame":frame,"physics":Engine.get_physics_frames()-zero,"phase":r.get("phase"),"attack":sword.attack_id,"progress":sword.progress,"hits":hits.size(),"origin":str(player.global_position),"target":str(target.global_position)})
		if rendered:
			RenderingServer.force_draw()
			var img:=root.get_texture().get_image()
			if img.is_empty() or img.save_png(destination.path_join("%03d.png" % frame))!=OK:
				check(false,"frame saved",{"frame":frame});reject();return
	check(attacks.size()==2 and sword.phase=="idle","two synthetic clicks gave a finished singlehand pair",{"attacks":attacks.size(),"last_phase":sword.phase})
	check(hits.size()>=1,"stock training dummy received real hit",{"hits":hits.size(),"player":str(player.global_position),"point":str(target.global_position)})
	reject()
