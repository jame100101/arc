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

var active_capture := false
var sample_zero := -1
var samples: Array[Dictionary] = []
var observer: LateObserver
var human_snapshots: Array[Dictionary] = []

func export_pose_mesh(list: Array, n: MeshInstance3D, f: PackedVector3Array, group: String) -> void:
	if f.is_empty(): return
	var data := PackedFloat32Array()
	data.resize(f.size()*3)
	for i in f.size():
		data[i*3] = f[i].x
		data[i*3+1] = f[i].y
		data[i*3+2] = f[i].z
	var t := n.global_transform
	list.append({"mesh":{"label":str(n.name),"group":group,"xyz":Array(data)},
		"pose":[t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,
			t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]})

func inspect_skin(label: String, gun: Node) -> void:
	var posed: Array = []

	var sk: Skeleton3D = player.get_node("Model").skeleton
	var rows: Array[Dictionary] = []
	for n in sk.find_children("*","MeshInstance3D",true,false):
		if n.skin==null or not n.is_visible_in_tree() or n.mesh==null: continue
		var bound := n.get_skin_reference()!=null
		var baked: ArrayMesh
		if bound: baked = n.bake_mesh_from_current_skeleton_pose()
		var faces := PackedVector3Array() if baked==null else baked.get_faces()
		export_pose_mesh(posed,n,faces,"body" if str(n.name) in ["SuperHero_Male","FittedTrousers"] else "cosmetic")
		rows.append({"mesh":str(n.name),"bound":bound,"faces":faces.size()/3, "baked_hash":hash(faces),
			"rest_hash":hash(n.mesh.get_faces()),"blend_shapes":n.get_blend_shape_count()})
	human_snapshots.append({"phase":label,"process":Engine.get_process_frames(),
		"physics":Engine.get_physics_frames(),"rows":rows})
	print("ARC_HUMAN_BAKE|",label,"|",JSON.stringify(rows))
	if not rendered: return
	for n in gun.pose.weapon.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree() and n.mesh != null:
			export_pose_mesh(posed,n,n.mesh.get_faces(),"rifle")
	var f := FileAccess.open(output.get_base_dir().path_join("mesh-"+label+".json"),FileAccess.WRITE)
	if f == null:
		check(false,"human phase geometry output unavailable "+label)
		return
	var meshes := []
	var poses := []
	for record in posed:
		meshes.append(record.mesh);poses.append(record.pose)
	f.store_string(JSON.stringify({"meshes":meshes,"frames":[{"index":int(label),"tick":Engine.get_physics_frames(),
		"holster_time":gun.holster_time,"poses":poses}]}))
	f.close()

func capture_stow(gun: Node) -> void:
	if not active_capture: return
	var tick := Engine.get_process_frames()
	if sample_zero < 0: sample_zero = tick
	if (tick-sample_zero)%2 != 0: return # Consecutive 15 Hz samples of 30 FPS simulation.
	var i := samples.size()
	var pose = gun.pose
	samples.append({"index":i,"process":tick,"time":gun.holster_time,"holstering":gun.holstering,
		"equipped":gun.equipped,"docked":pose.back_stowed,
		"weapon_visible":pose.weapon.visible,"weapon_position":str(pose.weapon.global_position),
		"debug":pose.stow_debug.duplicate(true),"ammo":gun.ammo,"reserve":gun.reserve})
	if i in [1,10,24]:
		if rendered: RenderingServer.force_draw()
		inspect_skin(str(i),gun)
		if rendered:
			var shot := root.get_texture().get_image()
			var ok := shot != null and not shot.is_empty() and shot.get_size() == FRAME_SIZE
			if ok: ok = shot.save_png(output.get_base_dir().path_join("stow-%04d.png" % i)) == OK
			check(ok,"paired human frame "+str(i))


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
		"rendered":rendered,"engine":Engine.get_version_info().get("string",""),"events":marks,"samples":samples,"playback_fps":15,"skin_snapshots":human_snapshots,
		"steps":evidence,"failures":failures,"frames":Engine.get_process_frames()-frame_zero,
		"method":"normal scene and synthetic InputEvent keyboard/mouse; not OS/device input or a full sortie; normal M1 input and actual rifle stow, fixed right/back review camera only"}, "  "))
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
	if not check(menu.selection_summary.text.ends_with("人类") or APPEARANCE.active_id() == APPEARANCE.HUMAN,
		"default human selection retained"): finish(); return
	mark("human_default")
	await frames(27)
	if not await deploy(): finish(); return
	var model := player.get_node("Model")
	var skeleton: Skeleton3D = model.skeleton
	var shell := skeleton.get_node_or_null("RobotShell")
	if not check(shell == null and skeleton.get_bone_count()>0
		and snapshot().get("active",{}).get("character_id") == APPEARANCE.HUMAN,
		"normal M1 with default live human body"): finish(); return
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
	await frames(35)
	mark("ready_rifle")
	# A review-only camera, separate from the game's rig and input.
	# Frame the production skeleton and prop from behind/right at a fixed position.
	var review := Camera3D.new()
	review.fov = 45.0
	review.near = 0.05
	mission.add_child(review)
	review.global_position = player.global_position + Vector3(2.7,1.60,1.25)
	review.look_at(player.global_position + Vector3(0.1,1.48,0.02),Vector3.UP)
	review.make_current()
	await frames(8)
	if not check(review.current,"isolated near-side review camera active"): finish(); return
	observer = LateObserver.new()
	observer.process_priority = 250
	observer.sample = func(): capture_stow(gun)
	root.add_child(observer)
	var before := Vector2i(gun.ammo,gun.reserve)
	active_capture = true
	await frames(4)
	await tap_key(KEY_F)
	await frames(45)
	active_capture = false
	var in_motion := 0
	var visible_docked := 0
	for i in samples.size():
		var row:Dictionary = samples[i]
		if i > 0: check(int(row.process) == int(samples[i-1].process)+2,"regular 15 Hz stow sample "+str(i))
		if row.holstering: in_motion += 1
		if row.docked and row.weapon_visible: visible_docked += 1
	check(samples.size()==28 and in_motion>=18 and visible_docked>=3,"full live pose and stable back stage",{"samples":samples.size(),"motion":in_motion,"docked":visible_docked})
	check(not gun.equipped and not gun.holstering and gun.pose.back_stowed and Vector2i(gun.ammo,gun.reserve)==before, "normal F commits actual rifle stow with ammo preserved")
	finish()
