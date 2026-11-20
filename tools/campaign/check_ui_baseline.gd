extends SceneTree
## Visual baseline only: run compatibility renderer under Xvfb, synthetic UI input.
const MENU := "res://scenes/front_menu.tscn"
const TRAINING := "res://scenes/field_run.tscn"
const FOREST := "res://scenes/maps/pine_forest.tscn"
var output := ""
var size_expected := Vector2i(1280,720)
var require_assets := true
var failures: Array[String] = []
var shots: Array[Dictionary] = []
var checks: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, name: String) -> bool:
	checks.append({"name":name,"pass":condition})
	if not condition:
		failures.append(name)
	return condition

func tick(n := 1) -> void:
	for i in n:
		await process_frame

func enter(path: String, timeout_ms := 30000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < timeout_ms:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == path:
			if path != FOREST or bool(current_scene.get("ready_for_play")):
				await tick(4)
				return true
		await tick()
	return false

func mouse_event(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.global_position = at
	ev.pressed = down
	Input.parse_input_event(ev)

func click(c: Control) -> void:
	var at := c.get_global_transform_with_canvas() * (c.size * 0.5)
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)
	await tick()
	mouse_event(at,true)
	await tick()
	mouse_event(at,false)
	await tick(3)

func press(code: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await tick(2)

func snap(id: String) -> void:
	# Avoid burning software-render time while waiting for scene/input ticks.
	RenderingServer.force_draw()
	await tick()
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	var path := output.path_join(id + ".png")
	if not check(img != null and not img.is_empty(),id+" image nonempty"):
		return
	check(img.get_size()==size_expected,id+" exact dimensions")
	var average := img.duplicate() as Image
	average.resize(16,9,Image.INTERPOLATE_LANCZOS)
	var lo := 2.0
	var hi := -1.0
	for x in 16:
		for y in 9:
			var light := average.get_pixel(x,y).get_luminance()
			lo = minf(lo,light)
			hi = maxf(hi,light)
	check(hi - lo >= 0.04,id+" nonuniform frame")
	check(img.save_png(path)==OK,id+" saved")
	shots.append({"name":id,"size":[img.get_width(),img.get_height()],"path":path,"luminance_spread":hi-lo})

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output=arg.trim_prefix("--output=")
		elif arg.begins_with("--size="):
			var parts:=arg.trim_prefix("--size=").split("x")
			if parts.size()==2:
				size_expected=Vector2i(int(parts[0]),int(parts[1]))
		elif arg=="--allow-missing-assets":
			require_assets=false
	if output.is_empty() or DisplayServer.get_name()=="headless":
		push_error("--output=<absolute dir> and a real render display required")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(output)
	root.size=size_expected
	RenderingServer.render_loop_enabled=false
	var raw_thumbnail:=FileAccess.file_exists("res://assets/ui/maps/pine_forest.png")
	var raw_robot:=FileAccess.file_exists("res://assets/characters/original_endoskeleton/original-endoskeleton.glb")
	if require_assets:
		check(raw_thumbnail,"exact checkout forest thumbnail present")
		check(raw_robot,"exact checkout robot GLB present")
	change_scene_to_file(MENU)
	if not check(await enter(MENU),"native main menu enters"):
		finish(raw_thumbnail,raw_robot);return
	var menu = current_scene
	check(menu.selected==0,"training default selection")
	await snap("01_main_menu")
	await click(menu.map_buttons[1])
	check(menu.selected==1 and menu.selection_summary.text.contains("松林溪谷"),"mouse selects real forest map")
	var thumbnail_loaded: bool = menu.preview.texture != null
	if require_assets:
		check(thumbnail_loaded,"forest preview loaded, not fallback")
	await snap("02_forest_selected")
	await click(menu.map_buttons[0])
	await click(menu.start_button)
	if not check(await enter(TRAINING),"native training launch"):
		finish(raw_thumbnail,raw_robot,thumbnail_loaded);return
	await snap("03_training_hud")
	await press(KEY_ESCAPE)
	var hud = current_scene.get_node("HUD")
	var player = current_scene.get_node("Player")
	check(paused and hud._menu=="pause" and not player.input_enabled,"Escape opens training pause and suppresses player input")
	var return_button: Button
	for b in hud._buttons:
		if b.text.contains("返回主菜单"):
			return_button=b
	if not check(is_instance_valid(return_button),"return menu button present"):
		finish(raw_thumbnail,raw_robot,thumbnail_loaded);return
	await click(return_button)
	if not check(await enter(MENU),"native pause returns to main menu"):
		finish(raw_thumbnail,raw_robot,thumbnail_loaded);return
	menu=current_scene
	await click(menu.map_buttons[1])
	await click(menu.start_button)
	if not check(await enter(FOREST),"native forest launch and terrain ready"):
		finish(raw_thumbnail,raw_robot,thumbnail_loaded);return
	hud=current_scene.get_node("HUD")
	player=current_scene.get_node("Player")
	check(hud._instruments.map_ready and hud._instruments._map_viewport.world_3d==current_scene.get_world_3d(),"forest live minimap shares gameplay world")
	await snap("04_forest_hud")
	await press(KEY_TAB)
	var inv = hud._inventory
	check(paused and inv.visible and hud._menu=="inventory" and not player.input_enabled,"Tab opens native inventory and isolates player")
	check(inv.grids.size()==6 and inv.cells.size()==252,"six slot grids, 252 cells unchanged")
	await snap("05_forest_backpack")
	await press(KEY_TAB)
	check(not paused and not inv.visible and player.input_enabled,"Tab closes inventory and restores controls")
	await press(KEY_ESCAPE)
	check(paused and hud._menu=="pause" and not player.input_enabled,"Escape opens forest pause")
	check(hud._settings_controls.any(func(c): return c is HSlider and c.is_visible_in_tree()),"real pause sensitivity control visible")
	await snap("06_forest_pause_settings")
	await press(KEY_ESCAPE)
	check(not paused and player.input_enabled,"Escape resumes actual forest")
	finish(raw_thumbnail,raw_robot,thumbnail_loaded)

func finish(raw_thumbnail: bool, raw_robot: bool, thumbnail_loaded := false) -> void:
	var summary := {"format":1,"method":"Godot actual scenes with viewport mouse / key injection; software rendering if llvmpipe configured; not human or GPU acceptance","checks":checks,"shots":shots,"failures":failures,"width":size_expected.x,"height":size_expected.y,"strict_assets":require_assets,"forest_thumbnail_source_present":raw_thumbnail,"forest_preview_texture_loaded":thumbnail_loaded,"robot_source_present":raw_robot}
	var f := FileAccess.open(output.path_join("result.json"),FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary,"  "))
		f.close()
	else:
		failures.append("cannot write result.json")
	print("ARC_UI_BASELINE|size=",size_expected,"|shots=",shots.size(),"|checks=",checks.size(),"|failures=",failures)
	RenderingServer.render_loop_enabled=true
	quit(0 if failures.is_empty() and shots.size()==6 else 1)
