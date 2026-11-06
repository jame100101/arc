extends SceneTree
## Real-runtime armor capture, driven only by synthetic actions/keyboard/mouse.
## Drives actual input and renders actual game; no teleports, scene/stat/item writes.
var mission: Node3D
var pc: PlayerController
var rig: CameraRig
var inventory: Control
var movement := Vector3.ZERO
var camera_heading := 0.0
var capture_frames := 0
var failures := 0
var events: Array[Dictionary] = []
var out := "res://../frames/fullarmor"
var headless := false
func _initialize() -> void:
	headless = DisplayServer.get_name() == "headless"
	run.call_deferred()
func check(ok: bool, title: String) -> void:
	print(("PASS|" if ok else "FAIL|")+title)
	if not ok: failures += 1
func release_motion() -> void:
	movement=Vector3.ZERO
	for action in ["move_forward","move_back","move_left","move_right"]: Input.action_release(action)
func apply_motion() -> void:
	for action in ["move_forward","move_back","move_left","move_right"]: Input.action_release(action)
	if movement.length()<0.01:return
	var direction:=Basis(Vector3.UP,-rig.yaw)*movement.normalized()
	if absf(direction.x)>0.02: Input.action_press("move_right" if direction.x>0 else "move_left",absf(direction.x))
	if absf(direction.z)>0.02: Input.action_press("move_back" if direction.z>0 else "move_forward",absf(direction.z))
func frames(n: int) -> void:
	for i in n:
		if not paused:
			var delta_yaw:=clampf(wrapf(camera_heading-rig.yaw,-PI,PI),-0.035,0.035)
			if absf(delta_yaw)>0.001:
				var mouse:=InputEventMouseMotion.new()
				mouse.relative=Vector2(-delta_yaw/rig.mouse_sensitivity,0)
				Input.parse_input_event(mouse)
			apply_motion()
		await process_frame
		if not headless: await RenderingServer.frame_post_draw
		capture_frames+=1
func key(code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code;event.keycode=code;event.pressed=down
		Input.parse_input_event(event)
		await frames(2)
func shot(label: String) -> void:
	if not headless: root.get_texture().get_image().save_png(out+"/"+label+".png")
	var state: Dictionary=mission.get_ui_state()
	events.append({"name":label,"frame":capture_frames,"time_seconds":capture_frames/30.0,"position":str(pc.global_position),"state":pc.get_state_name(),"supplies":state.supplies,"powered":state.powered,"completed":state.completed,"player_stats":state.player_stats,"inventory_visible":inventory.visible,"armor":mission.armor.get_state(),"armor_spawn_available":not mission.armor.targets[0].taken})
	print("SHOT|",label,"|frame=",capture_frames,"|pos=",pc.global_position,"|stats=",state.player_stats)
func walk_to(goal: Vector3, title: String, turn_camera := true) -> void:
	for i in 420:
		var d:=goal-pc.global_position;d.y=0
		if d.length()<0.24:
			release_motion();await frames(7)
			print("WAYPOINT|",title,"|",pc.global_position)
			return
		movement=d.normalized()
		if turn_camera and d.length()>0.7: camera_heading=atan2(-d.x,-d.z)
		await frames(1)
	release_motion();failures+=1
	push_error("Route blocked: "+title+" "+str(pc.global_position))
	finish()
func interact(title: String) -> void:
	release_motion();camera_heading=0.0
	await frames(18)
	Input.action_press("interact")
	await frames(22);shot(title+"_hold")
	await frames(22);Input.action_release("interact")
	await frames(24);shot(title+"_secured")
func point(design: Vector2) -> Vector2:
	return inventory.canvas.position + design*inventory.canvas.scale
func click(design: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	var p:=point(design)
	var motion:=InputEventMouseMotion.new()
	motion.position=p;motion.global_position=p;Input.parse_input_event(motion)
	await frames(4)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=p;event.global_position=p;event.button_index=which
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if down and which==MOUSE_BUTTON_LEFT else 0
		event.pressed=down;Input.parse_input_event(event);await frames(4)
func drag(from_design: Vector2,to_design: Vector2) -> void:
	var start:=point(from_design);var target:=point(to_design)
	var press:=InputEventMouseButton.new()
	press.position=start;press.global_position=start;press.button_index=MOUSE_BUTTON_LEFT
	press.button_mask=MOUSE_BUTTON_MASK_LEFT;press.pressed=true;Input.parse_input_event(press)
	await frames(8)
	var previous:=start
	for i in range(1,31):
		var motion:=InputEventMouseMotion.new()
		motion.position=start.lerp(target,float(i)/30.0);motion.global_position=motion.position
		motion.relative=motion.position-previous;motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		previous=motion.position;Input.parse_input_event(motion);await frames(1)
	var release:=InputEventMouseButton.new()
	release.position=target;release.global_position=target;release.button_index=MOUSE_BUTTON_LEFT
	release.pressed=false;Input.parse_input_event(release);await frames(10)
func item_center(id: int) -> Vector2:
	var item:Dictionary=inventory.items[id]
	return inventory.grids[int(item.grid)].origin+Vector2(item.cell)*60.0+Vector2(30,30)
func finish() -> void:
	release_motion()
	var result: Dictionary={"source_commit":"9ebd35956f7c43f0984aa5f09218876648231625","input":"scripted keyboard, mouse and action inputs; no human control","rendering":"actual Godot runtime, offline fixed 30 fps movie capture; software Mesa llvmpipe","teleports":0,"gameplay_state_writes":0,"source_changes":"nine independent armor slots expanded from first armor delivery, based on verified 9ebd359","completed":mission.completed,"failures":failures,"render_frames":capture_frames,"events":events}
	var file:=FileAccess.open(out+("/preflight.json" if headless else "/recording-events.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t"))
	print("RECORDING_RESULT|failures=",failures,"|frames=",capture_frames,"|completed=",mission.completed)
	quit(failures)
func wheel(steps: int) -> void:
	for i in absi(steps):
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_WHEEL_UP if steps>0 else MOUSE_BUTTON_WHEEL_DOWN
		event.pressed=true;Input.parse_input_event(event)
		await frames(3)
func collect(slot: String, goal: Vector3, title: String) -> void:
	await walk_to(goal,title,false)
	camera_heading=0.0;await frames(8)
	check(mission.get_ui_state().interaction_kind=="armor","Reach real armor pickup: "+slot)
	Input.action_press("interact");await frames(42);Input.action_release("interact")
	await frames(12)
	check(mission.armor.equipment[slot].equipped,"Actual hold equips "+slot)
	shot(title)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1920,1080)
	mission=load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission);current_scene=mission
	pc=mission.get_node("Player");rig=pc.get_node("CameraRig")
	inventory=mission.get_node("HUD")._inventory
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var evidence:=CanvasLayer.new();evidence.layer=30;root.add_child(evidence)
	var badge:=Label.new();badge.text="9 ARMOR SLOTS  |  SCRIPTED INPUT  |  GODOT 4.6  |  SOFTWARE RENDER"
	badge.add_theme_font_size_override("font_size",13);badge.modulate=Color(0.9,0.9,0.86,0.7)
	badge.position=Vector2(1000,1059);evidence.add_child(badge)
	await frames(25);shot("00_nine_ground_pickups")
	await collect("chest",Vector3(2.7,0,10.3),"01_chest")
	await collect("helmet",Vector3(5.8,0,13.35),"02_helmet")
	await collect("shoulder_l",Vector3(8.5,0,13.35),"03_left_shoulder")
	await collect("shoulder_r",Vector3(11.2,0,13.35),"04_right_shoulder")
	await collect("belt",Vector3(11.2,0,9.35),"05_belt")
	await collect("glove_r",Vector3(8.5,0,9.35),"06_right_glove")
	await collect("glove_l",Vector3(5.8,0,9.35),"07_left_glove")
	await collect("legs",Vector3(-5.5,0,13.35),"08_leg_armor")
	await collect("boots",Vector3(-8.5,0,13.35),"09_boots")
	check(mission.armor.get_state().equipped_count==9,"All nine independent armor slots equipped")
	# Face north using actual focus input, then orbit the usual third-person camera.
	camera_heading=0.0;await frames(15);Input.action_press("aim");await frames(24);Input.action_release("aim")
	await wheel(3);await frames(16);shot("10_full_set_back")
	camera_heading=PI-0.3;await frames(95);shot("11_full_set_front")
	await key(KEY_C);await frames(24);shot("12_full_set_crouch")
	await key(KEY_C);await frames(12)
	camera_heading=0.0;await frames(95);await wheel(-3)
	await key(KEY_TAB);await frames(30);await click(Vector2(1020,310));await frames(20);shot("13_nine_live_inventory_slots")
	check(inventory.visible and mission.armor.selected_slot=="helmet","Inventory selects exact helmet slot")
	await click(Vector2(2265,1282));await frames(18)
	check(not mission.armor.equipment.helmet.equipped and mission.armor.get_state().equipped_count==8,"Inventory drops only selected helmet")
	shot("14_helmet_unequipped_only")
	Input.action_press("interact");await frames(42);Input.action_release("interact");await frames(14)
	check(mission.armor.get_state().equipped_count==9,"Dropped helmet re-equips without changing other slots")
	await walk_to(Vector3(-2,0,11.5),"open_lane",false)
	camera_heading=0;await frames(15)
	movement=Vector3.FORWARD;Input.action_press("sprint");await frames(25);shot("15_full_set_running")
	Input.action_release("sprint");release_motion();await frames(8)
	Input.action_press("roll");await frames(2);Input.action_release("roll");await frames(8);shot("16_full_set_roll");await frames(30)
	Input.action_press("jump");await frames(8);Input.action_release("jump");await frames(5);shot("17_full_set_jump");await frames(32)
	await key(KEY_TAB);await frames(25);await click(Vector2(1020,590));await frames(15);shot("18_leg_slot_selected")
	await key(KEY_TAB);await key(KEY_G);await frames(15)
	check(not mission.armor.equipment.legs.equipped and mission.armor.equipment.boots.equipped,"G drops selected leg armor but preserves boots")
	shot("19_legs_removed_boots_remain")
	Input.action_press("interact");await frames(43);Input.action_release("interact");await frames(15)
	check(mission.armor.get_state().equipped_count==9,"Dropped legs re-equip independently")
	shot("20_complete_nine_piece_set")
	await frames(25);finish()
