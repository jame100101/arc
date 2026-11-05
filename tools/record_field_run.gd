extends SceneTree
## Full mission with synthetic action/mouse events. No teleports, direct mission
## writes, or skipped interactions. The gameplay camera is the actual CameraRig.
var mission: Node3D
var pc: PlayerController
var rig: CameraRig
var out := "res://artifacts/field-run/acceptance"
var movement := Vector3.ZERO
var camera_heading := 0.0
var capture_frames := 0
var events: Array[Dictionary] = []
var failures := 0
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	mission=load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	pc=mission.get_node("Player")
	rig=pc.get_node("CameraRig")
	run.call_deferred()
func release_motion() -> void:
	movement=Vector3.ZERO
	for action in ["move_forward","move_back","move_left","move_right"]:Input.action_release(action)
func apply_motion() -> void:
	for action in ["move_forward","move_back","move_left","move_right"]:Input.action_release(action)
	if movement.length()<0.01:return
	var direction:=Basis(Vector3.UP,-rig.yaw)*movement.normalized()
	if absf(direction.x)>0.02:Input.action_press("move_right" if direction.x>0 else "move_left",absf(direction.x))
	if absf(direction.z)>0.02:Input.action_press("move_back" if direction.z>0 else "move_forward",absf(direction.z))
func frames(n: int) -> void:
	for i in n:
		if not paused:
			var delta_yaw:=clampf(wrapf(camera_heading-rig.yaw,-PI,PI),-0.045,0.045)
			if absf(delta_yaw)>0.001:
				var mouse:=InputEventMouseMotion.new()
				mouse.relative=Vector2(-delta_yaw/rig.mouse_sensitivity,0)
				Input.parse_input_event(mouse)
			apply_motion()
		await process_frame
		await RenderingServer.frame_post_draw
		capture_frames+=1
func key(code: Key) -> void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=true
	Input.parse_input_event(event);await frames(1)
	event=InputEventKey.new();event.physical_keycode=code;event.pressed=false
	Input.parse_input_event(event)
func shot(label: String) -> void:
	root.get_texture().get_image().save_png(out+"/"+label+".png")
	var state: Dictionary=mission.get_ui_state()
	events.append({"name":label,"frame":capture_frames,"position":str(pc.global_position),"state":pc.get_state_name(),"mission_step":state.step,"supplies":state.supplies,"powered":state.powered,"completed":state.completed})
	print("SHOT|",label,"|",pc.global_position,"|",state.step)
func walk_to(goal: Vector3, name: String, turn_camera := true) -> void:
	for i in 360:
		var d:=goal-pc.global_position;d.y=0
		if d.length()<0.24:
			release_motion();await frames(7)
			print("WAYPOINT|",name,"|",pc.global_position)
			return
		movement=d.normalized()
		if turn_camera and d.length()>0.7:camera_heading=atan2(-d.x,-d.z)
		await frames(1)
	release_motion();failures+=1
	push_error("Route blocked: "+name+" "+str(pc.global_position))
	quit(1)
func interact(name: String) -> void:
	release_motion();camera_heading=0.0
	await frames(22)
	Input.action_press("interact")
	await frames(21);shot(name+"_hold")
	await frames(22);Input.action_release("interact")
	await frames(10);shot(name+"_secured")
func run() -> void:
	var evidence:=CanvasLayer.new();evidence.layer=30;root.add_child(evidence)
	var badge:=Label.new();badge.text="SCRIPTED INPUT  /  REAL GODOT RENDER  /  30 FPS"
	badge.add_theme_font_size_override("font_size",10);badge.modulate=Color(0.9,0.9,0.86,0.7)
	badge.position=Vector2(root.get_visible_rect().size.x * 0.5 - 190, root.get_visible_rect().size.y - 18);evidence.add_child(badge)
	await frames(24);shot("01_field_hud")
	camera_heading=-0.28;await frames(22)
	Input.action_press("aim");await frames(18);shot("02_focus_camera")
	Input.action_release("aim");await key(KEY_Q);await frames(15);shot("03_left_shoulder")
	await key(KEY_Q);camera_heading=0;await frames(15)
	await key(KEY_H);await frames(20);shot("04_controls");await key(KEY_H)
	await walk_to(Vector3(-5.3,0,5.5),"supply_a")
	camera_heading=0;await frames(25)
	Input.action_press("interact");await frames(10);Input.action_release("interact");await frames(6)
	print("CANCEL|progress=",mission.get_ui_state().interaction_progress)
	await interact("05_supply_a")
	await key(KEY_TAB);await frames(24);shot("06_inventory");await key(KEY_TAB)
	await walk_to(Vector3(0,0,2),"central_lane")
	await walk_to(Vector3(5.4,0,1),"stair_foot")
	camera_heading=0
	await walk_to(Vector3(5.4,1.5,-1.5),"stairs_mid",false);shot("07_stair_ascent")
	await walk_to(Vector3(5.4,1.5,-4.5),"stair_top",false)
	await walk_to(Vector3(7,1.5,-4.5),"supply_b",false)
	await interact("08_supply_b")
	await walk_to(Vector3(5.4,1.5,-4.5),"return_stair_top")
	await walk_to(Vector3(5.4,0,1),"stair_descent");shot("09_stair_descent")
	# Return to the platform via its 1.5m mantle face, using the same Space action.
	await walk_to(Vector3(8.8,0,1),"mantle_lane")
	await walk_to(Vector3(8.8,0,-1.75),"mantle_approach")
	camera_heading=0;await frames(18)
	movement=Vector3.FORWARD;await frames(4)
	Input.action_press("jump");await frames(1);Input.action_release("jump")
	await frames(12);shot("10_mantle_pull")
	await frames(22);release_motion();await frames(10);shot("11_mantle_top")
	await walk_to(Vector3(5.4,1.5,-4.5),"return_platform")
	await walk_to(Vector3(5.4,0,1),"return_stair_descent")
	await walk_to(Vector3(0,0,1),"return_lane")
	await walk_to(Vector3(0,0,-9.4),"battery_lane")
	await walk_to(Vector3(-5.5,0,-9.4),"battery_approach")
	await interact("12_battery")
	await walk_to(Vector3(0,0,-13),"gate_lane")
	await walk_to(Vector3(4.5,0,-14.3),"console")
	await interact("13_relay")
	await walk_to(Vector3(0,0,-16.5),"gate_approach")
	camera_heading=0;await frames(24);shot("14_open_gate")
	await walk_to(Vector3(0,0,-24),"extraction")
	release_motion();await frames(38);shot("15_extraction_progress")
	await frames(100);shot("16_mission_complete")
	await key(KEY_ESCAPE);await frames(18);shot("17_pause_menu")
	if not mission.completed:failures+=1
	var file:=FileAccess.open(out+"/acceptance_events.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"input":"scripted action and mouse events; no human input","teleports":0,"mission_state_writes":0,"completed":mission.completed,"failures":failures,"render_frames":capture_frames,"events":events},"\t"))
	print("ACCEPTANCE|completed=",mission.completed," failures=",failures)
	quit(failures)
