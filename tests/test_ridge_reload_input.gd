extends "res://tests/test_ridge_input.gd"
## Real menu, authored rifle pickup and actual input; no seeded ammo or move.
const PROFILE := "user://arc_campaign_v1.json"
var gun: Node
var bag_hud: Node
var film_dir := ""
var elapsed_steps := 0
var captured: Array[Dictionary] = []

func film_ticks(count: int = 1) -> void:
	for i in count:
		await ticks()
		if film_dir.is_empty(): continue
		elapsed_steps += 1
		if elapsed_steps % 2 != 0: continue
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var name := "%04d.png" % (captured.size() + 1)
		if frame == null or frame.get_size() != Vector2i(1280,720) or frame.save_png(film_dir.path_join(name)) != OK:
			check(false, "capture of actual game frame failed", {"frame": name})
			film_dir = ""
			return
		captured.append({"name": name, "step": elapsed_steps, "ammo": gun.ammo, "reserve": gun.reserve,
			"paused": paused, "reloading": gun.reloading, "reload_ratio": live().reload_ratio})

func finish() -> void:
	if not film_dir.is_empty():
		var f := FileAccess.open(film_dir.path_join("frames.json"), FileAccess.WRITE)
		if check(f != null and captured.size() > 100, "actual continuous samples saved",
				{"count": captured.size(), "driver": DisplayServer.get_name()}):
			f.store_string(JSON.stringify(captured))
	super.finish()

func run() -> void:
	root.size = Vector2i(1280, 720)
	var requested := OS.get_environment("ARC_RIDGE_RELOAD_FRAMES")
	if not requested.is_empty():
		if not check(mode == "reload-pause" and OS.get_environment("ARC_RIDGE_RELOAD_ISOLATED") == "1"
				and DisplayServer.get_name() == "X11" and DirAccess.dir_exists_absolute(requested)
				and DirAccess.get_files_at(requested).is_empty(), "empty capture folder on isolated X11 profile"):
			finish(); return
		film_dir = requested
	if not check(mode in ["reload-pause", "reload-jump", "reload-stow"], "known normal reload test mode"):
		finish(); return
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary front menu loads"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if await _deploy() and await _arm(): await reload_interrupted()
	finish()

func live() -> Dictionary:
	return bag_hud.get("_instruments").combat_values(mission.get_ui_state())

func ammo_is(magazine: int, reserve: int) -> bool:
	var hud := live()
	return gun.ammo == magazine and gun.reserve == reserve and hud.ammo == magazine and hud.reserve == reserve

func reload_interrupted() -> void:
	gun = mission.firearm
	bag_hud = mission.get_node("HUD")
	var profile := snapshot()
	var primary := FileAccess.get_sha256(PROFILE)
	var backup := FileAccess.get_sha256(PROFILE + ".bak")
	var start_ammo: int = gun.ammo
	var start_reserve: int = gun.reserve
	var shot_base: int = gun.shots_fired
	if not check(start_ammo == 24 and start_reserve == 96 and ammo_is(start_ammo,start_reserve),
		"honest initial rifle ammo appears in the live HUD authority"): return
	await ticks(35)
	await film_ticks(8)
	_mouse_edge(MOUSE_BUTTON_LEFT, true)
	await film_ticks(3)
	_mouse_edge(MOUSE_BUTTON_LEFT, false)
	await film_ticks(26)
	if not check(gun.shots_fired == shot_base+1 and ammo_is(start_ammo-1,start_reserve),
		"ordinary single LMB is accepted, spending exactly one round without injected damage or ammunition",
		{"actual":gun.shots_fired-shot_base,"hud":live()}): return
	push_key(KEY_R,true)
	await film_ticks(50)
	var underway := live()
	if not check(gun.reloading and underway.reloading and underway.reload_ratio > 0.15
		and underway.reload_ratio < 0.50 and ammo_is(start_ammo-1,start_reserve),
		"ordinary R advances only the meter with no intermediate transfer", {"hud":underway}): return
	if mode == "reload-pause":
		push_key(KEY_ESCAPE, true)
		await film_ticks(3)
		push_key(KEY_ESCAPE, false)
		await film_ticks(4)
		var resume: Button
		for node in bag_hud.find_children("*", "Button", true, false):
			if node.is_visible_in_tree() and node.text == "继续行动":
				resume = node
				break
		if not check(paused and bag_hud.get("_menu") == "pause" and resume != null
			and not live().reloading and live().reload_ratio == 0.0 and ammo_is(start_ammo-1,start_reserve),
			"actual pause cancels in-flight reload on both weapon and live HUD"): return
		await film_ticks(30 if not film_dir.is_empty() else 225)
		if not check(paused and await click(resume) and not paused and player.input_enabled
			and ammo_is(start_ammo-1,start_reserve), "real visible Resume restores the original unpaid sortie"): return
	elif mode == "reload-stow":
		var before_stow := player.global_position
		await tap_key(KEY_F)
		if not check(gun.holstering and not gun.reloading and ammo_is(start_ammo-1,start_reserve),
			"ordinary F starts stow and cancels active reload before transferring"): return
		for i in 180:
			if not gun.holstering: break
			await ticks()
		if not check(not gun.equipped and not gun.holstering and gun.owns_rifle() and gun.pose.back_stowed
			and gun.ammo == start_ammo-1 and gun.reserve == start_reserve,
			"ordinary stow completes with the owned rifle and no ammo transfer"): return
		await ticks(35)
		if not check(player.global_position.distance_to(before_stow)<0.3 and Input.is_action_pressed("firearm_reload"),
			"held R through stow did not fire the legacy player reset"): return
		await tap_key(KEY_5)
		await ticks(35)
		if not check(gun.equipped and not gun.reloading and ammo_is(start_ammo-1,start_reserve),
			"normal 5 re-equips the same partial magazine without resurrecting reload"): return
	else:
		push_key(KEY_SPACE,true)
		await ticks(2)
		push_key(KEY_SPACE,false)
		if not check(not player.is_on_floor() and not gun.reloading and not live().reloading
			and live().reload_ratio == 0.0 and ammo_is(start_ammo-1,start_reserve),
			"ordinary jump interrupts active reload once airborne"): return
		for i in 100:
			if player.is_on_floor(): break
			await ticks()
		if not check(player.is_on_floor() and not paused, "same sortie lands without an injected movement change"): return
	await film_ticks(42 if not film_dir.is_empty() else 225)
	if not check(Input.is_action_pressed("firearm_reload") and not gun.reloading
		and ammo_is(start_ammo-1,start_reserve) and live().reload_ratio == 0.0,
		"still-held R never restarts the interrupted reload after input is live",
		{"hud":live()}): return
	push_key(KEY_R,false)
	await film_ticks(6)
	push_key(KEY_R, true)
	await film_ticks(3)
	push_key(KEY_R, false)
	await film_ticks(4)
	if not check(gun.reloading and live().reloading and ammo_is(start_ammo-1,start_reserve),
		"only a fresh R begins the next reload"): return
	var transfers := 0
	var prior: Vector2i = Vector2i(gun.ammo,gun.reserve)
	for i in 230:
		await film_ticks()
		var current: Vector2i = Vector2i(gun.ammo,gun.reserve)
		if current != prior:
			transfers += 1
			prior = current
	if not check(transfers == 1 and ammo_is(start_ammo,start_reserve-1)
		and not gun.reloading and not live().reloading and live().reload_ratio == 0.0
		and gun.shots_fired == shot_base + 1,
		"resumed control plus one complete fresh reload transfers exactly one round once",
		{"transfers":transfers,"hud":live()}): return
	check(snapshot() == profile and FileAccess.get_sha256(PROFILE) == primary
		and FileAccess.get_sha256(PROFILE + ".bak") == backup,
		"actual rifle input never rewrites either campaign file or advances the mission",
		{"primary":primary,"backup":backup})
