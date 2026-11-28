extends "res://tools/campaign/qa_full_ridge_movie.gd"
## Separate continuous natural defeat/retry take. Do not inject a storage or damage fault.
const RETRY_EXPECTED := ["menu", "first_spawn", "defeat", "retry_menu", "second_spawn", "equipped", "wave_1_clear", "wave_2_clear", "defense_complete", "settlement", "return"]

func _deploy(receipt_count: int = 5) -> bool:
	if receipt_count == 6:
		mark("retry_menu")
		await frames(36)
	if not await super._deploy(receipt_count): return false
	mark("first_spawn" if receipt_count == 5 else "second_spawn")
	return true

func _capture(file: String) -> bool:
	if file != "03-ridge-failure.png" or not check(paused and get_button_named("CampaignReturn") != null and get_button_named("CampaignRetrySave") == null,
		"natural defeat shows ordinary Return, never Retry Save"):
		return false
	mark("defeat")
	await frames(72)
	return true

func finish() -> void:
	if process_frame.is_connected(sample_ammo): process_frame.disconnect(sample_ammo)
	for k: Key in keys.keys(): push_key(k,false)
	var ids: Array = milestones.map(func(m: Dictionary): return m.id)
	var complete := failures.is_empty() and ids == RETRY_EXPECTED
	var report := {"fps":30,"rendered":windowed,"complete":complete,
		"events":milestones,"shots":shot_markers,"ammo_start":ammo_start,"ammo_end":ammo_end,
		"steps":evidence,"failures":failures,"engine_frames":Engine.get_process_frames()-zero,
		"method":"continuous ordinary menu, live-scout defeat without shooting or storage fault, return and redeploy, actual rifle equip/two-wave defense/timed extraction; synthetic inputs with existing aim seam"}
	var f := FileAccess.open(output, FileAccess.WRITE)
	if f == null:
		quit(2); return
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	print("RIDGE_RETRY_MOVIE_RESULT|",milestones.size(),"|",evidence.size(),"|",failures.size(),"|",shot_markers.size())
	quit(0 if complete else 1)

func run() -> void:
	zero = Engine.get_process_frames()
	windowed = DisplayServer.get_name() != "headless"
	mode = "failure"
	if not check(not output.is_empty() and (windowed or "--headless-check" in OS.get_cmdline_user_args()),"explicit capture mode") or not check(not windowed or (root.size == Vector2i(1280,720) and RenderingServer.render_loop_enabled),"real 720p render"):
		finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign),"campaign singleton available"): finish(); return
	mark("menu")
	await frames(39)
	if not await _deploy() or not await _enemy_failure(): finish(); return
	retry_failure_receipt = snapshot().get("receipts", {}).get("sortie-6", {}).duplicate(true)
	if not check(retry_failure_receipt.get("outcome") == "failed" and retry_failure_receipt.get("rewards", {}).is_empty()
		and snapshot().get("active", {}).get("id") == "sortie-7" and shot_markers.is_empty(),
		"unpaid first sortie retained; new sortie starts before any logged shot"): finish(); return
	# Select seven-receipt success assertions only after the natural first loss and normal redeploy.
	mode = "failure-save-clear"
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
