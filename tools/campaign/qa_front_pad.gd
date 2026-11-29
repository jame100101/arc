extends "res://tests/test_normal_sortie.gd"

func button(code: JoyButton, held: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = held
	e.device = 0
	Input.parse_input_event(e)

func tap_pad(code: JoyButton) -> void:
	button(code,true)
	await frames(2)
	button(code,false)
	await frames(2)

func focused() -> String:
	var control := root.gui_get_focus_owner() as Button
	return str(control.name)+":"+control.text if is_instance_valid(control) else ""


const TRAIN := "res://scenes/field_run.tscn"

func spawn_hold(label: String) -> bool:
	button(JOY_BUTTON_A,true)
	Input.flush_buffered_events()
	var front:=current_scene
	if label=="returning menu":
		if not check(not front.loading, "mapped A waits for button release"):
			button(JOY_BUTTON_A,false)
			return false
		button(JOY_BUTTON_A,false)
		Input.flush_buffered_events()
	if not check(front.loading, label+" begins actual asynchronous load"):
		button(JOY_BUTTON_A,false)
		return false
	if not check(await wait_scene(TRAIN),label+" arrives at ordinary training scene"):
		button(JOY_BUTTON_A,false)
		return false
	var avatar := current_scene.get_node("Player") as CharacterBody3D
	var peak := avatar.global_position.y
	for i in range(20):
		await ticks(1)
		peak=maxf(peak,avatar.global_position.y)
	button(JOY_BUTTON_A,false)
	await ticks(3)
	return check(peak<0.15 and avatar.is_on_floor(),label+" no ghost jump from held A",{"high_y":peak,"at_end":str(avatar.global_position)})

func snap(name: String) -> bool:
	var dir:=OS.get_environment("ARC_FRONT_PAD_FRAMES")
	if dir.is_empty():return true
	await frames(3)
	var pic:=root.get_texture().get_image()
	return check(pic!=null and pic.get_size()==Vector2i(1280,720)
		and pic.save_png(dir.path_join(name+".png"))==OK,"window "+name)

func run() -> void:
	root.size=Vector2i(1280,720)
	if not check(not FileAccess.file_exists("user://arc_campaign_v1.json"),"fresh profile"):
		finish();return
	if not check(change_scene_to_file(MENU)==OK and await wait_scene(MENU),"ordinary front menu"):
		finish();return
	await frames(8)
	var front:=current_scene
	await tap_pad(JOY_BUTTON_DPAD_UP)
	if not check(focused().ends_with(":人类"),"cold D-pad goes from Start to Human"):finish();return
	await tap_pad(JOY_BUTTON_DPAD_LEFT)
	if not check(focused().ends_with(":机械骨骼"),"cold D-pad reaches Mechanical"):finish();return
	await tap_pad(JOY_BUTTON_A)
	if not check(root.get_node("ArcCampaign").snapshot().get("character_id")=="endoskeleton",
		"cold A chooses Mechanical and saves identity"):finish();return
	await tap_pad(JOY_BUTTON_DPAD_RIGHT)
	await tap_pad(JOY_BUTTON_DPAD_DOWN)
	if not check(focused()=="Start:开始训练","D-pad returns to Start"):finish();return
	button(JOY_BUTTON_A,true);Input.flush_buffered_events()
	if not check(front.loading and focused()=="Cancel:取消","cold A starts load and focuses cancel"):
		button(JOY_BUTTON_A,false);finish();return
	button(JOY_BUTTON_A,false);button(JOY_BUTTON_B,true);Input.flush_buffered_events()
	button(JOY_BUTTON_B,false)
	if not check(not front.loading and focused()=="Start:开始训练","B cancels and restores Start focus"):
		finish();return
	await frames(30)
	if not check(current_scene==front and root.get_node("ArcCampaign").snapshot().get("active",{}).is_empty(),"canceled load does not enter or start sortie"):
		finish();return
	if not await snap("01-cancelled"):finish();return
	if not await spawn_hold("cold menu"):
		finish();return
	await tap_pad(JOY_BUTTON_START)
	if not check(paused and focused().ends_with(":继续行动"),"ordinary pause menu"):
		finish();return
	await tap_pad(JOY_BUTTON_DPAD_DOWN);await tap_pad(JOY_BUTTON_DPAD_DOWN)
	if not check(focused().ends_with(":返回主菜单"),"D-pad reaches Return to main menu"):
		finish();return
	await tap_pad(JOY_BUTTON_A)
	if not check(await wait_scene(MENU),"pad returns to ordinary main menu"):
		finish();return
	await frames(4)
	if not check(root.get_node("ArcCampaign").snapshot().get("character_id")=="endoskeleton"
		and focused()=="Start:开始训练","returning menu keeps selected Mechanical and restores Start"):
		finish();return
	if await spawn_hold("returning menu"):
		await snap("02-returning-spawn")
	finish()
