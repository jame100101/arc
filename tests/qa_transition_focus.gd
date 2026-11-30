extends "res://tests/test_depot_input.gd"
## Ordinary Depot settlement and Next, with a deterministic Window focus signal.
const FLOODWAY := "res://scenes/maps/floodway.tscn"

func run() -> void:
	if mode not in ["focus", "control"]:
		check(false, "expected --mode=focus or --mode=control")
		finish()
		return
	root.size = VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless" and DirAccess.dir_exists_absolute(visual_dir)
			and DirAccess.get_files_at(visual_dir).is_empty(), "new directory and real window renderer"):
			finish()
			return
		RenderingServer.render_loop_enabled = false
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary front menu"):
		finish()
		return
	campaign = root.get_node("ArcCampaign")
	if await deploy_depot() and await drive_depot() and _settlement("one earned Depot payout before Next"):
		await follow_next()
	finish()

func follow_next() -> void:
	var previous := snapshot()
	var old: WeakRef = weakref(current_scene)
	var next := get_button_named("CampaignContinue")
	if not check(is_instance_valid(next) and next.text=="下一关" and await click(next), "ordinary Next begins transition"): return
	var overlay := root.get_node("ArcMissionTransition")
	if not check(overlay.busy and paused and current_scene==old.get_ref(), "still on the outgoing settlement behind the fade"): return
	if mode == "focus":
		# Not a window-manager claim. Inject the actual subscribed signal at the
		# fragile boundary, after the click and before the incoming node exists.
		root.focus_exited.emit()
	var deadline := Time.get_ticks_msec()+40000
	while overlay.busy and Time.get_ticks_msec()<deadline:
		await frames()
		if DisplayServer.get_name()=="headless": OS.delay_msec(2)
	if not check(not overlay.busy and old.get_ref()==null and is_instance_valid(current_scene)
		and current_scene.scene_file_path==FLOODWAY and bool(current_scene.get("ready_for_play")), "incoming Floodway is ready and the overlay is hidden"): return
	mission=current_scene
	player=mission.get_node("Player")
	var controls := mission.get_node("FieldControls")
	var profile := snapshot()
	if not check(profile.get("receipts")==previous.get("receipts") and profile.get("stash")==previous.get("stash")
		and profile.get("active", {}).get("mission_id")=="floodway_transit", "same earned rewards and one incoming assignment"): return
	if not await _capture("03-floodway-arrival.png"): return
	if mode == "control":
		check(not paused and player.input_enabled and not controls.menu_open, "focused Next still resumes normally")
		return
	if not check(paused and controls.menu_open and not player.input_enabled and not controls.camera.input_enabled,
		"outgoing focus loss keeps the incoming mission paused with the usual menu"): return
	var pos: Vector3 = player.global_position
	push_key(KEY_W,true)
	await frames(12)
	push_key(KEY_W,false)
	if not check(player.global_position.distance_to(pos)<0.002 and snapshot()==profile, "paused input cannot move or advance the active record"): return
	var resume := root.gui_get_focus_owner() as Button
	if not check(is_instance_valid(resume) and resume.text=="继续行动" and await click(resume), "ordinary Continue resumes the incoming mission"): return
	await ticks(10)
	if not check(not paused and not controls.menu_open and player.input_enabled and snapshot()==profile, "resume keeps the same sortie and settlements"): return
	push_key(KEY_W,true)
	await ticks(22)
	push_key(KEY_W,false)
	check(player.global_position.distance_to(pos)>0.15,"fresh movement works after explicit resume")
