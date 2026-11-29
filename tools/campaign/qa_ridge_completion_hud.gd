extends "res://tests/test_ridge_input.gd"
## Optional normal-entry success run. Only observes every magazine decrement.
var zero := 0
var review_dir := OS.get_environment("ARC_RIDGE_HUD_REVIEW")
var baseline := OS.get_environment("ARC_RIDGE_HUD_BASELINE") == "1"
var cue: Dictionary = {}

func review_hud() -> void:
	# Observe first settled HUD updates after the real defense commit.
	await frames(3)
	var hud := mission.get_node("HUD")
	var state: Dictionary = hud.get("_state")
	var lens := mission.get_node("RelayBeacon/Lens") as MeshInstance3D
	var tint := (lens.material_override as StandardMaterial3D).emission
	var toast := str(hud.get("_toast")) if float(hud.get("_toast_remaining")) > 0 else ""
	var detail := str(state.get("objective_detail", ""))
	var active := str(state.get("objective_zh", ""))
	var live := toast if not toast.is_empty() and not bool(state.get("objective_detail_priority",false)) else detail
	cue = {"main": active, "detail": live, "toast": toast, "beacon": tint.to_html(), "position": str(player.global_position), "camera": str(root.get_camera_3d().global_transform) if root.get_camera_3d() != null else ""}
	if not check(active == "传输完成，前往北侧撤离点"
		and tint.to_html() == "75d9a7ff"
		and live == ("中继传输完成 · 前往北侧撤离" if baseline else "在北侧撤离点停留三秒")
		and not paused and not bool(state.get("completed", false)), "Ridge completion cue before payout", cue):
		return
	if windowed:
		RenderingServer.force_draw()
		var shot := root.get_texture().get_image()
		check(shot != null and not shot.is_empty() and shot.get_size() == Vector2i(1280,720) and shot.save_png(review_dir.path_join("complete.png")) == OK, "real completed-defense capture")

var windowed := false
var firearm: Node3D
var ammo_start := -1
var ammo_end := -1
var shot_markers: Array[Dictionary] = []
var milestones: Array[Dictionary] = []
var trace_errors: Array[String] = []
const EXPECTED := ["menu", "spawn", "equipped", "wave_1_clear", "wave_2_clear", "defense_complete", "settlement", "return"]

func mark(id: String) -> void:
	var frame := Engine.get_process_frames() - zero
	milestones.append({"id":id, "frame":frame})
	print("RIDGE_MOVIE_MARK|",id,"|",frame)

func sample_ammo() -> void:
	if not is_instance_valid(firearm): return
	var state: Dictionary = firearm.get_state()
	var ammo := int(state.ammo)
	if ammo == ammo_end: return
	if ammo != ammo_end - 1 or state.reloading:
		trace_errors.append("unexpected reload or unobserved decrement")
	else:
		var frame := Engine.get_process_frames() - zero
		shot_markers.append({"frame":frame,"ammo":ammo,"shots_played":int(firearm.audio_shots_played)})
		print("RIDGE_MOVIE_SHOT|",frame,"|",ammo)
	ammo_end = ammo

func _arm() -> bool:
	if not await super._arm(): return false
	firearm = mission.firearm
	ammo_start = int(firearm.get_state().ammo)
	ammo_end = ammo_start
	if not check(ammo_start == 24, "original full rifle magazine at normal equip"): return false
	process_frame.connect(sample_ammo)
	mark("equipped")
	return true

func _wave(index: int, count: int) -> bool:
	if not await super._wave(index, count): return false
	mark("wave_%d_clear" % index)
	return true

func _pending(events: Array, receipts: int, label: String) -> bool:
	var ok := super._pending(events, receipts, label)
	if ok and events == [EVENT]:
		mark("defense_complete")
		review_hud()
	return ok

func finish() -> void:
	if process_frame.is_connected(sample_ammo): process_frame.disconnect(sample_ammo)
	for k: Key in keys.keys(): push_key(k,false)
	var ids: Array = milestones.map(func(m: Dictionary): return m.id)
	var complete := failures.is_empty() and ids == EXPECTED and not cue.is_empty()
	var report := {"fps":30,"rendered":windowed,"complete":complete,
		"hud_cue":cue,"events":milestones,"shots":shot_markers,"ammo_start":ammo_start,"ammo_end":ammo_end,
		"steps":evidence,"failures":failures,"engine_frames":Engine.get_process_frames()-zero,
		"method":"normal menu, actual rifle pickup and equip, ordinary synthetic WASD/LMB through camera aiming seam, two waves and real timed extraction"}
	var f := FileAccess.open(output, FileAccess.WRITE)
	if f == null:
		quit(2); return
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	print("RIDGE_MOVIE_RESULT|",milestones.size(),"|",evidence.size(),"|",failures.size(),"|",shot_markers.size())
	quit(0 if complete else 1)

func run() -> void:
	zero = Engine.get_process_frames()
	windowed = DisplayServer.get_name() != "headless"
	if not check(not output.is_empty() and (windowed or "--headless-check" in OS.get_cmdline_user_args()),"explicit capture mode") or not check(not windowed or (root.size == Vector2i(1280,720) and RenderingServer.render_loop_enabled),"real 720p render"):
		finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign),"campaign singleton available"): finish(); return
	mark("menu")
	await frames(39)
	if not await _deploy(): finish(); return
	mark("spawn")
	if not await _defend() or not _settlement(): finish(); return
	mark("settlement")
	await frames(85)
	sample_ammo()
	var hits := int(firearm.get_state().hits)
	if not check(trace_errors.is_empty() and ammo_end > 0 and shot_markers.size() == ammo_start-ammo_end and hits >= 10 and hits <= shot_markers.size() and int(firearm.audio_shots_played) == shot_markers.size(),
		"no reload or unlogged shot; hit count independent of recorded ammo and source playback",{"hits":hits,"shots":shot_markers.size(),"ammo":ammo_end,"errors":trace_errors}):
		finish(); return
	process_frame.disconnect(sample_ammo)
	if not await return_after_settlement(): finish(); return
	if not check(current_scene.entries.any(func(e): return e.get("mission_id") == "ridge_signal_cache"),"main menu shows optional Ridge contract"): finish(); return
	mark("return")
	await frames(36)
	finish()
