extends "res://tests/test_normal_sortie.gd"
## Same-route cloud rendered evidence and mouse/keyboard checks, not OS input.

func snapshot_line(bag: Control) -> Dictionary:
	var label: Label = bag.status_line
	var rect := label.get_global_rect()
	var font_size := label.get_theme_font_size("font_size")
	var width := label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	return {"text":label.text,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"px":font_size,"measured":width,"available":label.size.x}

func capture_frame(path: String) -> bool:
	if DisplayServer.get_name() == "headless": return true
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	return root.get_texture().get_image().save_png(path) == OK

func run() -> void:
	root.size = Vector2i(1280, int(OS.get_environment("ARC_FOOTER_HEIGHT")))
	if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	if mode == "forest":
		change_scene_to_file(MENU)
		if not await wait_scene(MENU) or not await deploy():
			quit(2)
			return
		if not await move_to(Vector3(17.7,0,34), "first authored supply") or not await interact("supply_a"):
			quit(3)
			return
	else:
		var field := load("res://scenes/field_run.tscn") as PackedScene
		mission = field.instantiate()
		root.add_child(mission)
		current_scene = mission
		player = mission.get_node("Player")
	await ticks(18)
	await tap_key(KEY_TAB)
	await frames(8)
	var bag: Control = mission.get_node("HUD").get("_inventory")
	check(paused and bag.visible,"Tab opens actual pause inventory")
	var line := snapshot_line(bag)
	var saved_state: Dictionary = mission.get_ui_state()
	check(line.text.contains("实际物资 %d/2" % (1 if mode=="forest" else 0)) and line.text.contains("生命"),"Footer values follow actual scene")
	check(line.measured <= line.available, "Normal footer fits",line)
	check(await capture_frame(output + ".png"),"Cloud frame captured when windowed")
	if OS.get_environment("ARC_FOOTER_EXPECT_NEW") == "1":
		check(line.px==22 and line.text.contains("转移物品 / 装备武器") and not line.text.contains("4 类实际武器"),"Concise truthful operation copy")
	# UI feedback-only fixture after the main route screenshot, no changes to in-game loadout.
	bag.show_weapon_feedback("装备提示检查")
	var temporary := snapshot_line(bag)
	check(temporary.text.contains("双击装备") and temporary.text.contains("右键收起") and temporary.measured <= temporary.available,"Feedback controls and width preserved")
	# A slow forest draw can outlast the normal wall-clock feedback timeout.
	# Only the steady footer is rendered for forest comparisons.
	if mode != "forest":
		check(await capture_frame(output + "-feedback.png"),"Training feedback frame captured")
	await tap_key(KEY_ESCAPE)
	check(not paused and not bag.visible and player.input_enabled,"Escape returns to same normal scene")
	var fresh_state: Dictionary = mission.get_ui_state()
	check(fresh_state.get("supplies") == saved_state.get("supplies") and fresh_state.get("battery") == saved_state.get("battery"),"Inventory overlay retains cargo and battery")
	var file := FileAccess.open(output+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"driver":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"resolution":[root.size.x,root.size.y],"line":line,"temporary":temporary,"failures":failures,"checks":evidence,"player_pos":str(player.global_position)}))
	file.close()
	quit(0 if failures.is_empty() else 1)
