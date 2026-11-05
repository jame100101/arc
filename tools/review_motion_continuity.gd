extends "res://tools/showcase.gd"
## Deterministic SCRIPTED INPUT, real engine rendering, no motion interpolation
## in post-production. Fixed inspection camera deliberately does not follow the
## stepped capsule; gameplay-camera segments exercise the unchanged CameraRig.
const BONES := ["pelvis","Head","hand_l","hand_r","foot_l","foot_r","calf_l","calf_r"]
var label: Label
var take_name := ""
var take_frame := 0
var samples: Array[Dictionary] = []
var take_number := 0
var record := false
var version := "CURRENT"

func frames(sec: float) -> void:
	for i in maxi(1,int(round(sec*30.0))):
		_apply_move()
		await process_frame
		if icam.current: anim.visible = true
		await RenderingServer.frame_post_draw
		if record:
			var b := {}
			for bone in BONES:
				var p: Vector3 = anim.get_final_bone_world(bone)
				b[bone] = [p.x,p.y,p.z]
			var p: Vector3 = pc.global_position
			var c: Vector3 = rig.get_camera().global_position
			samples.append({"take":take_name,"frame":take_frame,"state":pc.get_state_name(),"position":[p.x,p.y,p.z],"camera":[c.x,c.y,c.z],"bones":b})
			if take_frame in [18,24,30,36,42,48,54,60,66,72]:
				root.get_texture().get_image().save_png("%s/%02d_%s_f%03d.png" % [shots_dir,take_number,take_name,take_frame])
			take_frame += 1

func fixed_camera(at: Vector3, target: Vector3, fov := 48.0) -> void:
	icam_on = false
	icam.fov = fov
	icam.position = at
	icam.look_at(target)
	icam.make_current()

func begin_take(name: String, caption: String) -> void:
	take_name = name
	take_frame = 0
	take_number += 1
	label.text = "%s  |  %s\nScripted input / real Godot render / 30 fps\nOriginal white mannequin + Quaternius animation" % [version,caption]
	print("TAKE|%s" % name)
	record = true

func end_take() -> void:
	record = false
	release_all()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--version="): version = arg.trim_prefix("--version=")
	var layer := CanvasLayer.new()
	root.add_child(layer)
	label = Label.new()
	main.get_node("HUD").visible = false
	label.position = Vector2(18,16)
	label.add_theme_font_size_override("font_size",18)
	label.add_theme_color_override("font_shadow_color",Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x",2)
	label.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(label)
	# Normal 18cm stairs: jogging all the way up and back down, no cuts.
	await place(Vector3(L.STAIR_X,0.02,L.STAIR_Z0+1.5),0)
	fixed_camera(Vector3(L.STAIR_X-10.5,4.7,-8.5),Vector3(L.STAIR_X,1.4,-8.5),50)
	begin_take("stairs_jog","01  Stairs up + down / fixed camera")
	move_world = Vector3.FORWARD
	await frames(3.4)
	end_take()
	await frames(0.25)
	# Lower speed exposes foot planting and knee motion on individual treads.
	await place(Vector3(L.STAIR_X,0.02,L.STAIR_Z0+0.7),0)
	fixed_camera(Vector3(L.STAIR_X-5.8,3.2,-6.8),Vector3(L.STAIR_X,1.1,-6.8),50)
	Input.action_press("walk_toggle")
	await frames(1.0/30.0)
	Input.action_release("walk_toggle")
	begin_take("stairs_walk","02  Stair foot placement / fixed camera")
	move_world = Vector3.FORWARD
	await frames(3.6)
	end_take()
	# Real gameplay camera, not a tracking camera in the capture script.
	await place(Vector3(L.STAIR_X,0.02,L.STAIR_Z0+1.5),0)
	cam(Vector3.ZERO)
	begin_take("stairs_gameplay","03  Stairs / actual gameplay camera")
	move_world = Vector3.FORWARD
	await frames(3.4)
	end_take()
	# One complete mantle, hold forward during entry then stop on the top.
	await place(Vector3(L.MANTLE_X,0.02,L.MANTLE_Z+2),0)
	fixed_camera(Vector3(L.MANTLE_X+4.6,2.9,L.MANTLE_Z+1),Vector3(L.MANTLE_X,1.7,L.MANTLE_Z-0.2),50)
	begin_take("mantle_fixed","04  Mantle entry + pull + stand / fixed camera")
	move_world = Vector3.FORWARD
	await frames(0.4)
	Input.action_press("jump")
	await frames(1.0/30.0)
	Input.action_release("jump")
	await frames(0.8)
	release_all()
	await frames(0.8)
	end_take()
	await place(Vector3(L.MANTLE_X,0.02,L.MANTLE_Z+2),0)
	cam(Vector3.ZERO)
	begin_take("mantle_gameplay","05  Mantle / actual gameplay camera")
	move_world = Vector3.FORWARD
	await frames(0.4)
	Input.action_press("jump")
	await frames(1.0/30.0)
	Input.action_release("jump")
	await frames(0.8)
	release_all()
	await frames(0.8)
	end_take()
	# Vault guards neighboring traverse branch from regressions.
	await place(Vector3(L.VAULT_X,0.02,L.VAULT_Z+2),0)
	fixed_camera(Vector3(L.VAULT_X+7.0,2.8,L.VAULT_Z-1.4),Vector3(L.VAULT_X,1,L.VAULT_Z-1.4),55)
	begin_take("vault_fixed","06  Vault / adjacent traverse regression")
	move_world = Vector3.FORWARD
	await frames(0.4)
	Input.action_press("jump")
	await frames(1.0/30.0)
	Input.action_release("jump")
	await frames(1.1)
	release_all()
	await frames(0.4)
	end_take()
	var f := FileAccess.open(shots_dir+"/motion_frames.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":version,"input":"scripted","render_hz":30,"physics_hz":Engine.physics_ticks_per_second,"samples":samples}))
	quit()
