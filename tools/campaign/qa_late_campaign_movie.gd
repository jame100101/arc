extends "res://tests/qa_campaign_all_direct.gd"
## Late campaign from an earned three-clear profile. No renderer or runtime changes.
var zero := 0
var windowed := false
var outgoing_path := ""
var incoming_path := ""
var fade_out := false
var fade_in := false
var camera_ready := false
var ammo_start := -1
var ammo_end := -1
var shot_errors := 0
var audio_count := 0
var shots: Array[Dictionary] = []
var markers: Array[Dictionary] = []

func _mark(id: String) -> void:
	var frame := Engine.get_process_frames() - zero
	markers.append({"id":id,"frame":frame})
	print("LATE_MOVIE_MARK|",id,"|",frame)

func _observe() -> void:
	if not is_instance_valid(current_scene): return
	var path := current_scene.scene_file_path
	if not incoming_path.is_empty():
		var overlay := root.get_node("ArcMissionTransition")
		var alpha: float = overlay._shade.modulate.a if overlay._shade.visible else 0.0
		if overlay.busy and paused and alpha > 0.1:
			if path == outgoing_path and not fade_out:
				fade_out = true
				_mark("fade_out_" + path.get_file().get_basename())
			elif path == incoming_path and alpha < 0.95 and not fade_in:
				fade_in = true
				var actor := current_scene.get_node("Player") as Node3D
				var rig := actor.get_node("CameraRig") as CameraRig
				var camera := rig.get_camera()
				camera_ready = camera.global_position.y > actor.global_position.y + 0.8 and camera.global_position.distance_to(actor.global_position) > 1.0
				_mark("fade_in_" + path.get_file().get_basename())
	if path != Ridge or not is_instance_valid(mission) or mission != current_scene: return
	var firearm: Node3D = mission.firearm
	var state: Dictionary = firearm.get_state()
	if not state.equipped: return
	var ammo := int(state.ammo)
	audio_count = firearm.audio_shots_played
	if ammo_start < 0:
		ammo_start = ammo
		ammo_end = ammo
		_mark("ridge_equipped")
	elif ammo != ammo_end:
		if state.reloading or ammo != ammo_end - 1: shot_errors += 1
		ammo_end = ammo
		var frame := Engine.get_process_frames() - zero
		shots.append({"ammo":ammo,"frame":frame})
		print("LATE_MOVIE_SHOT|",frame,"|",ammo)

func _advance(id: String, scene_path: String, ordinal: int) -> bool:
	fade_out = false
	fade_in = false
	camera_ready = false
	outgoing_path = current_scene.scene_file_path
	incoming_path = scene_path
	var arrived := await super._advance(id,scene_path,ordinal)
	incoming_path = ""
	if not arrived or not check(fade_out and fade_in and camera_ready,"both visible fade intervals and camera ready for "+id):
		return false
	_mark("live_" + scene_path.get_file().get_basename())
	return true

func return_after_settlement() -> bool:
	if current_scene.scene_file_path == Ridge:
		_mark("ridge_debrief")
		await frames(75)
	return await super.return_after_settlement()

func run() -> void:
	zero = Engine.get_process_frames()
	windowed = DisplayServer.get_name() != "headless"
	if output.is_empty() or not check(not windowed or (root.size == Vector2i(1280,720) and RenderingServer.render_loop_enabled),"real 720p movie mode"):
		finish(); return
	scene_changed.connect(func():
		if is_instance_valid(current_scene) and current_scene.scene_file_path == MENU: _front_visits += 1)
	process_frame.connect(_observe)
	await _late_route()
	finish()

func _late_route() -> void:
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU),"normal menu"): return
	campaign = root.get_node("ArcCampaign")
	_mark("menu")
	await frames(39)
	var original := snapshot()
	if not _three_distinct(original) or not await Depot.deploy_depot(self,3): return
	_mark("depot_live")
	if not await Depot.drive_depot(self,false,3,_skip_capture,_unexpected_abandon) or not Depot._settlement(self,"actual M4 pays once",3): return
	if not _four_distinct(snapshot()): return
	_mark("depot_debrief")
	await frames(65)
	if not await _advance(FinalRoutes.FLOODWAY_ID,FinalRoutes.FLOODWAY,5): return
	if not await FinalRoutes._walk_clean(self,"west") or not FinalRoutes._settlement(self,"actual M5 pays once"): return
	var fifth := snapshot()
	_mark("floodway_debrief")
	await frames(65)
	if not await _advance("ridge_relay_defense",Ridge,6): return
	if not await FinalRoutes._clear_ridge(self,fifth) or not _completion_menu(): return
	if not check(_front_visits == 2 and root.get_node("ArcCampaign") == campaign,"single process, only initial/final menu",{"visits":_front_visits}): return
	for id in original.get("receipts",{}):
		if not check(snapshot().get("receipts",{}).get(id)==original.get("receipts",{}).get(id),"preserved earned "+id): return
	if not check(shot_errors == 0 and ammo_start == 24 and ammo_end > 0 and shots.size() == ammo_start-ammo_end and shots.size() == audio_count,
		"all Ridge decrements observed with no reload",{"ammo_start":ammo_start,"ammo_end":ammo_end,"shots":shots.size(),"audio_counter":audio_count}): return
	_mark("final_menu")
	await frames(36)

func finish() -> void:
	if process_frame.is_connected(_observe): process_frame.disconnect(_observe)
	for k: Key in keys.keys(): push_key(k,false)
	var complete: bool = failures.is_empty() and markers.size() == 13 and markers[-1].id == "final_menu"
	var f := FileAccess.open(output,FileAccess.WRITE)
	if f == null:
		quit(2); return
	f.store_string(JSON.stringify({"complete":complete,"rendered":windowed,"fps":30,"events":markers,
		"shots":shots,"ammo_start":ammo_start,"ammo_end":ammo_end,"engine_frames":Engine.get_process_frames()-zero,
		"steps":evidence,"failures":failures},"  "))
	f.close()
	print("LATE_MOVIE_RESULT|",markers.size(),"|",evidence.size(),"|",failures.size(),"|",shots.size())
	quit(0 if complete else 1)
