extends "res://tests/test_normal_sortie.gd"
const TRAINING := "res://scenes/field_run.tscn"
var rendered := false

func shoot_frame(name: String) -> void:
	if rendered:
		RenderingServer.force_draw()
		check(root.get_texture().get_image().save_png(output+"-"+name+".png")==OK,"Saved "+name)

func right_click(control: Control) -> void:
	var p := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var mv := InputEventMouseMotion.new()
	mv.position=p
	mv.global_position=p
	Input.parse_input_event(mv)
	await frames(2)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position=p
		e.global_position=p
		e.button_index=MOUSE_BUTTON_RIGHT
		e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_RIGHT if down else 0
		Input.parse_input_event(e)
		await frames(2)

func run() -> void:
	rendered = DisplayServer.get_name() != "headless"
	if rendered: RenderingServer.render_loop_enabled = false
	root.size=Vector2i(1280,800)
	change_scene_to_file(MENU)
	if not await wait_scene(MENU) or not await click(current_scene.find_child("Map_training",true,false)) or not await click(current_scene.start_button) or not await wait_scene(TRAINING):
		quit(2);return
	mission=current_scene
	player=mission.get_node("Player")
	await ticks(12)
	if not await move_to(Vector3(1.0,0,16.35),"normal Training rifle"):
		quit(3);return
	push_key(KEY_W,true)
	await ticks(7)
	push_key(KEY_W,false)
	await ticks(5)
	var state: Dictionary=mission.get_ui_state()
	if not check(str(state.get("interaction_id",""))=="rifle" and bool(state.get("interaction_ready",false)),"Normal rifle prompt",{"id":state.get("interaction_id"),"point":str(player.global_position)}):
		quit(4);return
	push_key(KEY_E,true)
	await ticks(78)
	push_key(KEY_E,false)
	await ticks(13)
	if not check(mission.firearm.owns_rifle() and not mission.firearm.equipped,"E pickups leaves actual rifle in backpack"):
		quit(5);return
	await tap_key(KEY_TAB)
	var hud: Node=mission.get_node("HUD")
	var bag: Control=hud.get("_inventory")
	var idx: int=bag.weapon_item_index("rifle")
	if not check(idx>=0 and paused and bag.visible,"Tab opens bag with rifle"):
		quit(6);return
	var record: Dictionary=bag.items[idx]
	var slot: Control
	for cell:Control in bag.cells:
		if cell.grid_id==record.grid and cell.cell==record.cell:
			slot=cell;break
	if not check(slot!=null,"Actual weapon cell available"):
		quit(7);return
	await shoot_frame("warm-bag")
	await right_click(slot)
	var feedback: String=bag.status_line.text
	var toast: String=hud._toast
	var variant:=OS.get_environment("ARC_EQUIP_NEW")=="1"
	var name_only: String=str(record.name)
	check(mission.firearm.equipped and bag.weapon_index_for_hand("main")>=0,"Real right-click equips rifle and main slot changes")
	check(toast==(name_only+" · 已装备" if variant else name_only) and feedback.begins_with(toast+"  ·  "),"Actual shared feedback",{"toast":toast,"footer":feedback})
	await shoot_frame("equip-bag")
	await tap_key(KEY_TAB)
	check(not paused and not bag.visible and mission.firearm.equipped and hud._toast==toast,"Return to game retains equipment and shared toast")
	await shoot_frame("equip-field")
	# Deliberately wait on the ordinary monotonic timeout; no production clock changes.
	await tap_key(KEY_TAB)
	while Time.get_ticks_msec() < bag._weapon_feedback_until:
		await process_frame
		if not rendered: OS.delay_msec(6)
	await frames(5)
	check(bag.status_line.text.begins_with("Tab / Esc 返回行动") and mission.firearm.equipped,"Normal footer returns after timeout")
	var final := FileAccess.open(output+".json",FileAccess.WRITE)
	final.store_string(JSON.stringify({"feedback":feedback,"toast":toast,"player":str(player.global_position),"evidence":evidence,"failures":failures,"driver":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name()}))
	final.close()
	quit(0 if failures.is_empty() else 1)
