extends "res://tests/test_normal_sortie.gd"
## Continuous Movie Maker companion. Same live buttons, physics and input as M1 QA.
const APPEARANCE := preload("res://scripts/player/appearance_catalog.gd")
const ENDO := preload("res://scripts/player/endoskeleton_shell.gd")
const FPS := 30
const FRAME_SIZE := Vector2i(1280,720)
class LateObserver extends Node:
	var sample: Callable
	func _process(_delta: float) -> void:
		sample.call()

var phase := ""
var samples: Array[Dictionary] = []
var counts := {}
var observer: LateObserver

func sample_camera(rig: CameraRig, camera: Camera3D, basis: Basis) -> void:
	if phase.is_empty(): return
	var i: int = counts.get(phase,0)
	var tick := Engine.get_process_frames()
	var p := player.get_global_transform_interpolated().origin
	var q := basis.inverse() * (camera.global_position - p)
	samples.append({"phase":phase,"index":i,"process":tick,"local":[q.x,q.y,q.z],"position":[p.x,p.y,p.z],
		"yaw":rig.get_yaw(),"fov":camera.fov,"obstructed":rig.last_obstructed,
		"blend":rig.get("_focus_blend"),"crouched":player.is_crouched})
	counts[phase]=i+1
	if rendered:
		RenderingServer.force_draw()
		var shot := root.get_texture().get_image()
		var ok := shot != null and not shot.is_empty() and shot.get_size() == FRAME_SIZE
		if ok: ok = shot.save_png(output.get_base_dir().path_join("%s-%04d.png" % [phase,i])) == OK
		if not ok: check(false,"actual frame write "+phase+" "+str(i))
		print("ARC_FRAME|",phase,"|",i,"|",tick)

var marks: Array[Dictionary] = []
var frame_zero: int
var rendered := false
var forest_probe := false

func mark(id: String) -> void:
	var frame := Engine.get_process_frames()
	var offset := frame - frame_zero
	marks.append({"id":id,"frame":offset,"seconds":float(offset)/FPS,"engine_process_frame":frame})
	print("ARC_MOVIE_MARK|",id,"|",offset)

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null:
		quit(2); return
	file.store_string(JSON.stringify({"schema":1,"fps":FPS,"width":FRAME_SIZE.x,"height":FRAME_SIZE.y,
		"rendered":rendered,"engine":Engine.get_version_info().get("string",""),"events":marks,"late_process_samples":samples,
		"steps":evidence,"failures":failures,"frames":Engine.get_process_frames()-frame_zero,
		"method":"normal scene and synthetic InputEvent keyboard/mouse; not OS/device input or a full sortie; open-ground crouch only, no roof"}, "  "))
	file.close()
	print("ARC_MOVIE_RESULT|%d marks|%d failures" % [marks.size(),failures.size()])
	quit(0 if failures.is_empty() and marks.size()==5 else 1)

func run() -> void:
	forest_probe="--forest-probe" in OS.get_cmdline_user_args()
	frame_zero=Engine.get_process_frames()
	rendered=DisplayServer.get_name()!="headless"
	if output.is_empty() or (not rendered and not "--headless-check" in OS.get_cmdline_user_args()):
		push_error("Set --evidence and use a renderer, or explicitly use --headless-check."); quit(2); return
	root.size=FRAME_SIZE
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	if not check(not rendered or (root.size==FRAME_SIZE and RenderingServer.render_loop_enabled), "720p continuous capture configured"):
		finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(campaign != null, "campaign session present"): finish(); return
	var menu := current_scene
	var start := snapshot()
	var fresh: bool = (start.get("active",{}).is_empty() and start.get("receipts",{}).is_empty()
		and start.get("character_id","") == APPEARANCE.HUMAN and APPEARANCE.active_id() == APPEARANCE.HUMAN
		and menu.status_label.text.is_empty())
	if not check(fresh, "menu has clean default human profile before mechanical selection",
		{"active":start.get("active",{}),"receipts":start.get("receipts",{}).size(),
		"character":APPEARANCE.active_id(),"status":menu.status_label.text}):
		finish(); return
	mark("menu")
	if rendered: RenderingServer.render_loop_enabled = false
	await frames(42)
	if not check(await click(menu.character_buttons[0]) and APPEARANCE.active_id() == APPEARANCE.ROBOT
		and menu.selection_summary.text.ends_with("机械骨骼"), "actual menu selected mechanical skeleton"): finish(); return
	mark("mechanical_selected")
	await frames(27)
	if not await deploy(): finish(); return
	var model := player.get_node("Model")
	var skeleton: Skeleton3D = model.skeleton
	var shell := skeleton.get_node_or_null("RobotShell")
	if not check(shell is ENDO and shell.parts.size() > 0 and skeleton.get_bone_count() > 0
		and snapshot().get("active",{}).get("character_id") == APPEARANCE.ROBOT,
		"normal M1 deployed the live mechanical shell"): finish(); return
	var rig: CameraRig=player.get_node("CameraRig")
	var camera:=rig.get_camera()
	if not check(camera!=null and camera.current,"normal player camera active"): finish(); return
	mark("forest")
	await frames(22)
	if not check(player.is_on_floor() and not player.is_crouched, "standing shoulder-camera segment"): finish(); return
	mark("standing")
	await frames(18) # Keep the full standing sample free of pickup/equip input.
	var gun: Node = mission.firearm
	await tap_key(KEY_E)
	await tap_key(KEY_5)
	if not check(gun.owns_rifle() and gun.equipped, "normal E picked up and 5 equipped authored rifle"): finish(); return
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	await frames(21)
	var aim_fov := camera.fov
	if not check(rig.is_focusing() and aim_fov < 58.0, "actual RMB enters rifle aim", {"fov":aim_fov}):
		_mouse_edge(MOUSE_BUTTON_RIGHT, false)
		finish(); return
	mark("rifle_aim")
	await frames(75)
	var baseline := rig.global_basis
	observer = LateObserver.new()
	observer.process_priority = 250
	observer.sample = func(): sample_camera(rig, camera, baseline)
	root.add_child(observer)
	phase = "ads_release"
	await frames(2)
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	await frames(12)
	phase = ""
	await frames(125)
	check(not rig.is_focusing() and float(rig.get("_focus_blend")) < 0.0001
		and absf(camera.fov-rig.fov_base) < 0.1 and not player.is_crouched, "fully settled neutral view before C", {"fov":camera.fov})
	phase = "crouch_only"
	await frames(2)
	await tap_key(KEY_C)
	await frames(5)
	phase = ""
	check(player.is_crouched and not rig.is_focusing() and player.is_on_floor(),"crouch with no ADS overlap")
	for n in ["ads_release","crouch_only"]:
		var previous := -1
		var count := 0
		for row in samples:
			if row.phase != n: continue
			var tick: int = row.process
			if previous >= 0 and not check(tick == previous+1,"consecutive "+n+" "+str(count)): break
			previous = tick
			count += 1
		check(count==14,"complete short "+n,{"frames":count})
	finish()
