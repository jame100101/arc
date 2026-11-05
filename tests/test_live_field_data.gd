extends SceneTree
## Actual shared-world map, character events and native restart, not display-only samples.
var mission: Node3D
var hud: CanvasLayer
var vitals: FieldVitals
var failures := 0
var assertions := 0
var output := "res://artifacts/live-field-data"
var audio_seen: Array[String] = []
func _initialize() -> void:
	node_added.connect(func(node: Node):
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D: audio_seen.append(str(node.name)))
	run.call_deferred()
func check(ok: bool,title: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|")+title)
func frames(n := 3) -> void:
	for i in n: await process_frame
func physics(n := 3) -> void:
	for i in n:
		await physics_frame
		await process_frame
func key(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
func tap(code: Key) -> void:
	key(code,true)
	await frames()
	key(code,false)
	await frames()
func place(pos: Vector3,yaw := 0.0) -> void:
	mission.player.teleport(pos,yaw)
	await physics(12)
func capture(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await frames(3)
	RenderingServer.force_draw()
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(output+"/"+title+".png") == OK,"Rendered "+title)
func run() -> void:
	root.size = Vector2i(1920,1080)
	if "--720" in OS.get_cmdline_user_args():
		root.size = Vector2i(1280,720)
		output += "/720p"
	DirAccess.make_dir_recursive_absolute(output)
	if DisplayServer.get_name() != "headless": RenderingServer.set_render_loop_enabled(false)
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics(20)
	hud = mission.get_node("HUD")
	vitals = mission.get_node("FieldVitals")
	var instruments: RefCounted = hud._instruments
	var main_camera := root.get_camera_3d()
	check(vitals.health == vitals.max_health and is_equal_approx(vitals.energy,vitals.max_energy),"Real character starts with full health and energy")
	check(mission.get_ui_state().player_stats == vitals.get_state(),"Mission exposes actual character data")
	var bars: Dictionary = instruments.bar_values(mission.get_ui_state())
	check(bars.connected and bars.health_ratio == 1 and bars.energy_ratio == 1,"Both reference-shaped bars bind to actual full ratios")
	check(bars.health_text == "1350/1350" and bars.energy_text == "275/275" and bars.level_text == "1","Status numbers use real configured profile data")
	check(instruments._map_viewport.world_3d == mission.get_world_3d(),"Circular map shares the actual scene World3D")
	check(instruments._map_image.texture == instruments._map_viewport.get_texture(),"Map image is a live ViewportTexture, not the preview terrain")
	check(instruments._map_camera != main_camera and root.get_camera_3d() == main_camera,"Top-down map camera does not replace player camera")
	check(instruments._map_camera.projection == Camera3D.PROJECTION_ORTHOGONAL,"Real scene map uses orthographic meter scale")
	var p: Vector3 = mission.player.global_position
	var north := p+Vector3(0,0,-13)
	var projected: Vector2 = instruments._map_camera.unproject_position(north)
	var mapped: Vector2 = instruments.MAP_AREA.position+projected/Vector2(instruments._map_viewport.size)*instruments.MAP_AREA.size
	check(mapped.distance_to(instruments.world_to_map(north)) < 0.1,"Camera north and live marker coordinates agree")
	check(instruments._map_image.material.shader.code.contains("length(UV-vec2(0.5))>0.5"),"Actual scene texture is clipped to reference circular silhouette")
	# A temporary render fixture proves the map responds to actual World3D geometry.
	if DisplayServer.get_name() != "headless":
		var probe := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2,1,2)
		probe.mesh = box
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1,0,1)
		probe.material_override = material
		mission.add_child(probe)
		probe.global_position = p+Vector3(8,1,4)
		await frames(3)
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		var raw: Image = instruments._map_viewport.get_texture().get_image()
		var pixel := Vector2i(instruments._map_camera.unproject_position(probe.global_position).round())
		var color := raw.get_pixelv(pixel)
		check(color.r > 0.6 and color.b > 0.6 and color.g < 0.4,"A real temporary scene mesh appears in the minimap render")
		probe.queue_free()
		await frames(3)
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		color = instruments._map_viewport.get_texture().get_image().get_pixelv(pixel)
		check(not (color.r > 0.6 and color.b > 0.6 and color.g < 0.4),"Removing actual geometry updates minimap content")
	await capture("01-real-scene-full-vitals")
	var energy_before := vitals.energy
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await physics(50)
	check(mission.player.is_sprinting and mission.player.move_velocity.length() > 4,"Genuine sprint occurs in the real scene")
	check(vitals.energy < energy_before-20 and vitals.health == vitals.max_health,"Actual sprint drains energy, not fake combat health")
	check(absf(instruments._map_camera.global_position.z-mission.player.global_position.z) < 0.01,"Live map camera follows actual movement")
	bars = instruments.bar_values(mission.get_ui_state())
	check(bars.energy_ratio < 1 and bars.health_ratio == 1,"Blue fill changes from real sprint data")
	await capture("02-sprinting-energy-drain")
	energy_before = vitals.energy
	key(KEY_SPACE,true)
	await physics(8)
	key(KEY_SPACE,false)
	await physics(2)
	check(mission.player.state == PlayerController.State.AIR and absf((energy_before-vitals.energy)-vitals.jump_cost) < 0.1,"Held sprint during real jump does not double-drain energy in air")
	await tap(KEY_TAB)
	var frozen_energy := vitals.energy
	await frames(40)
	check(paused and is_equal_approx(vitals.energy,frozen_energy),"Inventory pause freezes character regeneration/drain")
	check(hud._inventory.status_line.text.contains("生命 %d/%d" % [vitals.health,vitals.max_health]) and hud._inventory.status_line.text.contains("体力"),"Backpack footer exposes the same actual character values")
	check(not instruments._map_image.visible and instruments._map_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,"Inventory hides and disables live map rendering")
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await capture("03-inventory-pauses-vitals")
	await tap(KEY_TAB)
	await physics(180)
	check(is_equal_approx(vitals.energy,vitals.max_energy),"Rest regenerates real energy after its delay")
	check(instruments._map_image.visible and instruments._map_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,"Closing inventory restores live map")
	await tap(KEY_M)
	check(not instruments._map_image.visible and instruments._map_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,"M hides texture and stops extra viewport rendering")
	await tap(KEY_M)
	check(instruments._map_image.visible and root.get_camera_3d() == main_camera,"M restore retains original main camera")
	await place(Vector3(0,0.04,12))
	energy_before = vitals.energy
	key(KEY_SPACE,true)
	await physics(8)
	key(KEY_SPACE,false)
	await physics(3)
	check(mission.player.state == PlayerController.State.AIR,"Actual jump executes")
	check(absf((energy_before-vitals.energy)-vitals.jump_cost) < 0.1,"Jump charges once, without stale sprint drain in air")
	await physics(85)
	check(vitals.health == vitals.max_health,"Ordinary jump landing does not damage health")
	energy_before = vitals.energy
	key(KEY_V,true)
	await physics(3)
	key(KEY_V,false)
	await physics(3)
	check(mission.player.state == PlayerController.State.ROLL,"Actual roll executes")
	check(absf((energy_before-vitals.energy)-vitals.roll_cost) < 0.1,"Roll charges its real action cost once")
	await physics(45)
	await place(Vector3(0,0.04,12))
	# Low-energy fixture exercises the real exhaustion boundary under actual sprint input.
	vitals.energy = 10.0
	vitals.exhausted = false
	vitals._sync_gates()
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await physics(40)
	check(vitals.exhausted and vitals.energy == 0 and not mission.player.is_sprinting,"Exhaustion blocks held sprint through the actual controller")
	check(hud._toast.contains("体力耗尽"),"Real exhaustion produces actual feedback")
	var energy_zero := vitals.energy
	key(KEY_SPACE,true)
	await physics(2)
	key(KEY_SPACE,false)
	await physics(2)
	check(mission.player.state == PlayerController.State.GROUND and vitals.energy == energy_zero,"Insufficient energy blocks jump instead of inventing an action")
	key(KEY_V,true)
	await physics(2)
	key(KEY_V,false)
	await physics(2)
	check(mission.player.state != PlayerController.State.ROLL,"Insufficient energy blocks roll")
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await capture("04-energy-exhausted")
	await physics(390)
	check(not vitals.exhausted and is_equal_approx(vitals.energy,vitals.max_energy),"Delayed recovery restores full energy and sprint permission")
	await capture("05-energy-recovered")
	var health_before := vitals.health
	await place(Vector3(0,5,12))
	await physics(120)
	check(vitals.health > 0 and vitals.health < health_before,"A real hard fall reduces health through landed event")
	check(hud._toast.begins_with("跌落受伤"),"Actual fall damage has truthful feedback")
	bars = instruments.bar_values(mission.get_ui_state())
	check(bars.health_ratio > 0 and bars.health_ratio < 1 and bars.health_text.begins_with(str(vitals.health)+"/"),"Red bar and numerals reflect actual partial health")
	await capture("06-real-fall-health-loss")
	await place(Vector3(0,30,12))
	for i in 300:
		await physics(1)
		if vitals.health == 0: break
	await physics(20)
	check(vitals.health == 0 and not mission.player.input_enabled,"Fatal real fall incapacitates actor without fabricated combat")
	check(not vitals.get_state().alive and instruments.bar_values(mission.get_ui_state()).health_ratio == 0,"Zero health is real data and empty red fill")
	var stopped: Vector3 = mission.player.global_position
	key(KEY_W,true)
	await physics(20)
	key(KEY_W,false)
	check(mission.player.global_position.distance_to(stopped) < 0.02,"Zero-health actor cannot move")
	await capture("07-zero-health-incapacitated")
	await place(Vector3(-5.3,0,5.5))
	key(KEY_E,true)
	await physics(84)
	key(KEY_E,false)
	check(mission.cargo == 0 and mission._hold == 0 and not mission.get_ui_state().interaction_ready,"Zero health also blocks real pickup/hold readiness")
	mission.cargo = 2
	mission.battery = true
	mission.powered = true
	mission._door_y = 6
	mission._door.position.y = 6
	await place(mission.EXIT_CENTER)
	await physics(280)
	check(not mission.completed and mission.extraction == 0,"Zero health cannot finish an otherwise-ready extraction")
	await tap(KEY_ESCAPE)
	check(paused and not instruments._map_image.visible,"Pause hides map even while incapacitated")
	hud._buttons[1].grab_focus()
	await tap(KEY_ENTER)
	await physics(15)
	check(not paused and vitals.health == vitals.max_health and is_equal_approx(vitals.energy,vitals.max_energy),"Native Restart restores actual health and energy")
	check(mission.player.input_enabled and mission.player.vitals_can_sprint and vitals.get_state().alive,"Restart restores actual actor and sprint control")
	check(mission.cargo == 0 and not mission.powered and not mission.battery and hud._inventory.field_item_count() == 0,"Restart resets mission and actual backpack together")
	check(instruments._map_image.visible and absf(instruments._map_camera.global_position.z-mission.player.global_position.z) < 0.01,"Restart retains current live scene map")
	await capture("08-restarted-full-real-data")
	check(audio_seen.is_empty(),"No audio player introduced in live map, action, injury, death or restart")
	print("LIVE_FIELD_DATA_RESULT|assertions=%d|failures=%d|display=%s" % [assertions,failures,DisplayServer.get_name()])
	paused = false
	quit(1 if failures else 0)
