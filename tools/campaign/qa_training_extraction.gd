extends "res://tests/test_normal_sortie.gd"
## Normal Training field objective and restart. No writes to gameplay state.
const TRAIN := "res://scenes/field_run.tscn"
const SAVE := "user://arc_campaign_v1.json"
var dest := ""
var contacts: Array[String] = []
var clears := 0

func snap(name: String) -> bool:
	if dest.is_empty(): return true
	await frames(4)
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var frame := root.get_texture().get_image()
	return check(frame != null and frame.get_size()==Vector2i(1280,720)
		and frame.save_png(dest.path_join(name+".png"))==OK,"real rendered frame "+name)

func near(x: float,z: float,label: String) -> bool:
	return await move_to(Vector3(x,0,z),label,0.28)

func collect(id: String) -> bool:
	await ticks(8)
	var current: Dictionary=mission.get_ui_state()
	if not check(current.interaction_id==id and current.interaction_ready,
		"authored interaction prompt "+id,{"id":current.interaction_id,"position":str(player.global_position)}):
		return false
	if id != "console":
		if id == "supply_a" and not await snap("00-tap-prompt"): return false
		var pad := mode == "training-pad"
		if pad: push_pad(JOY_BUTTON_X,true)
		else: push_key(KEY_E,true)
		await ticks(5)
		if pad: push_pad(JOY_BUTTON_X,false)
		else: push_key(KEY_E,false)
		await ticks(8)
		return check(contacts.count(id)==1 and bool(current.get("interaction_tap", false)),
			"one normal tap commits "+id, {"events":contacts.duplicate()})
	push_key(KEY_E,true)
	await ticks(12)
	if not check(mission.get_ui_state().interaction_progress>0.08
		and not contacts.has(id),"brief hold advances but does not commit "+id):
		push_key(KEY_E,false);return false
	push_key(KEY_E,false);await ticks(4)
	if not check(mission.get_ui_state().interaction_progress==0.0
		and not contacts.has(id),"release cancels specifically "+id): return false
	push_key(KEY_E,true)
	await ticks(86)
	push_key(KEY_E,false)
	await ticks(5)
	return check(contacts.count(id)==1,"one normal hold commits "+id)

func push_pad(code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.device = 0
	event.pressed = pressed
	Input.parse_input_event(event)

func tap_pad(code: JoyButton) -> void:
	push_pad(code,true)
	await frames(2)
	push_pad(code,false)
	await frames(2)

func focus_text() -> String:
	var owner := root.gui_get_focus_owner() as Button
	return owner.text if is_instance_valid(owner) else ""

func pad_restart() -> bool:
	var hud := mission.get_node("HUD")
	await tap_pad(JOY_BUTTON_START)
	if not check(paused and hud.get("_menu")=="pause" and bool(hud.get("_using_pad"))
		and focus_text()=="继续行动","Start opens pause at Continue"):
		return false
	await tap_pad(JOY_BUTTON_DPAD_DOWN)
	if not check(focus_text()=="重新部署","one Down reaches Redeploy",{"focus":focus_text()}):
		return false
	if not await snap("05-pad-redeploy-focused"):return false
	await tap_pad(JOY_BUTTON_B)
	await ticks(4)
	if not check(not paused and mission.completed and clears==1,
		"B closes pause without redeploy or a duplicate completion"):return false
	await tap_pad(JOY_BUTTON_START)
	if not check(paused and focus_text()=="继续行动","reopening pause reselects Continue"):
		return false
	await tap_pad(JOY_BUTTON_DPAD_DOWN)
	push_pad(JOY_BUTTON_A,true)
	await frames(8)
	push_pad(JOY_BUTTON_A,false)
	await ticks(4)
	return check(not paused and not mission.completed and is_zero_approx(player.jump_buffer)
		and player.is_on_floor(),"A redeploys with no jump from held confirm",{"y":player.global_position.y})

func route() -> bool:
	if not await near(-5.3,5.5,"first supply") or not await collect("supply_a"):return false
	if not await near(0,2,"central lane") or not await near(5.4,1,"stair foot"):return false
	if not await near(5.4,-1.5,"stair ascent") or not await near(5.4,-4.5,"stair top"):return false
	if not await near(7,-4.5,"second supply") or not await collect("supply_b"):return false
	if not check(mission.cargo==2 and player.global_position.y>1.3,"both supplies include elevated pickup"):return false
	if not await near(5.4,-4.5,"return landing") or not await near(5.4,1,"stairs down"):return false
	if not await near(0,1,"lower lane") or not await near(0,-9.4,"battery lane"):return false
	if not await near(-5.5,-9.4,"power cell") or not await collect("battery"):return false
	if not await near(0,-13,"gate lane") or not await near(4.5,-14.3,"console"):return false
	if not await collect("console"):return false
	await ticks(112)
	if not check(mission.powered and mission.get("_door_y")>=5.8 and mission.extraction==0.0
		and contacts==["supply_a","supply_b","battery","console"] and clears==0,
		"real gate opens without presenting a completed extraction"):return false
	if not await near(0,-16.5,"open gate approach") or not await near(0,-20.5,"passed through gate"):return false
	if not await snap("01-exit-approach"):return false
	if not await near(0,-23.0,"inside exit"):return false
	await ticks(36)
	if not check(mission.extraction>0.1 and mission.extraction<0.75 and clears==0,
		"grounded dwell starts while mission incomplete",{"extraction":mission.extraction}):return false
	if not await snap("02-dwell"):return false
	if not await near(0,-20.6,"leave exit early"):return false
	if not check(mission.extraction==0.0 and clears==0,"leaving exit cancels dwell"):return false
	if not await snap("03-cancelled"):return false
	if not await near(0,-23.9,"return to exit"):return false
	if not check(mission.extraction>0.0 and clears==0,"reentry starts fresh dwell"):return false
	await ticks(258)
	if not check(mission.completed and clears==1 and is_equal_approx(mission.extraction,1.0),
		"actual full 4s dwell ends Training once"):return false
	if not await snap("04-cleared"):return false
	if mode=="training-pad":
		if not await pad_restart():return false
	else:
		await tap_key(KEY_ENTER)
	await ticks(12)
	if not check(not mission.completed and mission.cargo==0 and not mission.battery and not mission.powered
		and mission.extraction==0.0 and player.global_position.distance_to(Vector3(0,0.04,12))<0.1,
		"normal redeploy returns to fresh training state",{"position":str(player.global_position)}):return false
	if not await snap("05-restart"):return false
	return check(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE+".bak"),
		"Training did not write campaign progress")

func run() -> void:
	root.size=Vector2i(1280,720)
	dest=OS.get_environment("ARC_TRAIN_EXTRACT_FRAMES")
	if not check(OS.get_environment("ARC_TRAIN_EXTRACT_ISOLATED")=="1" and not FileAccess.file_exists(SAVE)
		and not FileAccess.file_exists(SAVE+".bak") and
		(dest.is_empty() or (DisplayServer.get_name()=="X11" and DirAccess.dir_exists_absolute(dest)
			and DirAccess.get_files_at(dest).is_empty())), "isolated fresh Training test"):
		finish();return
	if not check(change_scene_to_file(MENU)==OK and await wait_scene(MENU),"ordinary front menu"):
		finish();return
	if not check(await click(current_scene.find_child("Map_training",true,false))
		and await click(current_scene.start_button) and await wait_scene(TRAIN),"ordinary Training selection and deploy"):
		finish();return
	mission=current_scene;player=mission.get_node("Player")
	mission.connect("interaction_committed",func(id: String):contacts.append(id))
	mission.connect("mission_completed",func():clears+=1)
	await ticks(18)
	# The window renders each requested original frame; skip between evidence stills.
	if not dest.is_empty(): RenderingServer.render_loop_enabled=false
	await route()
	finish()
