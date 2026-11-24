extends "res://tests/test_normal_sortie.gd"

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal production menu loaded"): finish(); return
	campaign = root.get_node("ArcCampaign")
	print("PROFILE_OWNER|PID|%d|%s" % [OS.get_process_id(), mode])
	if mode == "listener":
		var initial := snapshot()
		var receipt: Dictionary = campaign.get("receipt")
		check(not current_scene.get("_profile_open_failed") and initial.get("active",{}).is_empty()
			and receipt.get("outcome") == "abandoned" and receipt.get("rewards",{}).is_empty()
			and bool(campaign.get("recovered_open_sortie")), "normal startup writes recovery receipt", {"snapshot":initial,"receipt":receipt})
		finish()
		return
	if not await deploy(): finish(); return
	var before := snapshot()
	check(before.get("active",{}).get("id") == "sortie-1" and before.get("receipts",{}).is_empty()
		and before.get("active",{}).get("interactions",[]).is_empty(), "genuine normal M1 is owned and at untreated spawn", {"snapshot":before})
	print("PROFILE_OWNER|OWNS_LIVE_SORTIE")
	var start := Time.get_ticks_msec()
	var marker := output.get_base_dir().path_join("continue-A")
	while not FileAccess.file_exists(marker) and Time.get_ticks_msec()-start < 70000:
		await process_frame
		OS.delay_msec(5)
	if not check(FileAccess.file_exists(marker),"owned A waited for independent B startup"): finish(); return
	check(before == snapshot() and is_instance_valid(mission) and player.input_enabled, "A still has its original active live sortie after B")
	if not await live_route(): finish(); return
	await frames(8)
	var err: int = campaign.get("last_error")
	check(campaign.current_outcome()=="extracted" and err == ERR_BUSY and campaign.get("receipt").is_empty()
		and get_button_named("CampaignRetrySave")!=null, "genuine route completes physically but cannot settle the stale profile",
		{"outcome":campaign.current_outcome(),"code":err,"expected":ERR_BUSY,"snapshot":snapshot()})
	await click(get_button_named("CampaignRetrySave"))
	check(int(campaign.get("last_error"))==ERR_BUSY and get_button_named("CampaignRetrySave")!=null,
		"actual Retry Save cannot recover after B's committed abandon")
	finish()
