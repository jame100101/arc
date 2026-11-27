extends "res://tests/test_durable_pulse.gd"
## Authored level, actual menu/keyboard/deploy/inventory input, no save writes.
const CHOICE_NODE := "RidgeLoadoutChoice"
const BASIC := "basic"
const ACTIVE_FIELD := "ridge_loadout"
const LABEL_BASIC := "基础"
const LABEL_PULSE := "晨星"

func _choice() -> Button:
	return current_scene.find_child(CHOICE_NODE,true,false) as Button

func _choice_visible() -> bool:
	var b := _choice()
	return is_instance_valid(b) and b.is_visible_in_tree()

func _selected() -> String:
	var m := current_scene
	return str(m.entries[m.selected].get("mission_id",""))

func _existing_menu() -> Dictionary:
	var m := current_scene
	var output := {}
	for b in m.map_buttons + m.character_buttons + [m.start_button,m.quit_button]:
		output[str(b.name)]={"rect":str(b.get_global_rect()),"mode":int(b.focus_mode),"next":str(b.focus_next),"previous":str(b.focus_previous)}
	return output

func _select_optional() -> bool:
	if not check(await click(get_button_named("Map_campaign")), "actual campaign carousel activated"): return false
	if not check(not _choice_visible(),"loadout remains outside first campaign mission"): return false
	for target in ["pine_survey","depot_dispatch","floodway_transit", ID,SIDE]:
		if not check(await click(get_button_named("MissionNext")) and _selected()==target, "actual carousel selected "+target): return false
		if target!=SIDE and not check(not _choice_visible(),"no chooser while selected mission is "+target): return false
	return true

func _label_contains(word: String) -> bool:
	var b:=_choice()
	return is_instance_valid(b) and b.is_visible_in_tree() and b.text.contains(word)

func _button_focus_chain() -> bool:
	var b := _choice()
	var m := current_scene
	var linked := false
	for i in 18:
		if root.gui_get_focus_owner()==b:
			linked=true
			break
		await tap_key(KEY_TAB)
	if not check(linked and b.has_focus(),"physical Tab reaches eligible chooser without test focus mutation"): return false
	var prior := b.text
	await tap_key(KEY_SPACE)
	return check(_label_contains(LABEL_PULSE) and b.text!=prior and not m.loading and current_scene==m
		and snapshot().get("active",{}).is_empty(),"physical Space changes actual choice without deploying")

func _stamp_is(path: String) -> bool:
	var active: Dictionary = snapshot().get("active",{})
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://arc_campaign_v1.json"))
	var persisted: Dictionary = disk.get("active",{}) if disk is Dictionary else {}
	var expected := path==PULSE
	var gun: Node3D = mission.get("firearm")
	var rows := pulse_rows()
	var targets := physical_pulse_targets()
	var collectible := 0
	for row in targets:
		if not row.taken and row.visual.visible and row.body.collision_layer!=0 and gun.can_pickup(row): collectible+=1
	_sortie_id=str(active.get("id",""))
	return check(active.get("mission_id")==SIDE and not _sortie_id.is_empty() and active.get(ACTIVE_FIELD)==path
		and persisted.get(ACTIVE_FIELD)==path and persisted.get("id")==_sortie_id and count_entitlement()==1
		and rows.size()==int(expected) and (not expected or not rows[0].get("equipped",false))
		and collectible==int(not expected), "authentic side active profile and physical issuance match "+path,
		{"active":active,"rows":rows.size(),"collectible":collectible})

func _launch_side(path: String) -> bool:
	var m := current_scene
	if not check(await click(m.start_button) and await wait_scene(RIDGE),"actual normal Start loads authored side world"): return false
	mission=current_scene
	player=mission.get_node("Player")
	await ticks(20)
	return _stamp_is(path)

func _restart_preserving(path: String) -> bool:
	var previous := _sortie_id
	await tap_key(KEY_ESCAPE)
	await frames(6)
	var restart: Button
	for node in mission.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and not node.is_queued_for_deletion() and node.text.contains("重新部署"):
			restart=node;break
	if not check(paused and restart!=null and await click(restart),"actual Esc pause and visible Redeploy button"): return false
	await ticks(32)
	if not _stamp_is(path): return false
	var row: Dictionary = snapshot().get("receipts",{}).get(previous,{})
	return check(not paused and _sortie_id!=previous and row.get("outcome")=="abandoned" and row.get("rewards",{}).is_empty(),
		"normal in-world restart preserved selection and minted no reward",{"prior":previous,"now":_sortie_id,"receipt":row})

func _immediate_cancel() -> bool:
	var m := current_scene
	var b: Button = m.start_button
	var p := b.get_global_transform_with_canvas()*(b.size*0.5)
	var motion := InputEventMouseMotion.new()
	motion.position=p;motion.global_position=p
	Input.parse_input_event(motion)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	if not check(m.loading and m.requested_mission==SIDE,"actual Start placed side launch into threaded-request state"): return false
	push_key(KEY_ESCAPE,true)
	Input.flush_buffered_events()
	await frames(2)
	push_key(KEY_ESCAPE,false)
	await frames(60)
	return check(current_scene==m and not m.loading and m.requested_path.is_empty() and m.requested_mission.is_empty()
		and snapshot().get("active",{}).is_empty() and _label_contains(LABEL_BASIC) and b.has_focus(),
		"normal Esc cancels pending async launch; no active sortie, choice/focus reset Basic")

func _basic_pickup() -> bool:
	if not await _grounded(PULSE_POINT,"authentic remaining Basic pickup"):return false
	await ticks(5)
	var state: Dictionary = mission.get_ui_state()
	if not check(state.get("interaction_ready") and state.get("interaction_id")==PULSE,"Basic retains real collectible pulse in world"): return false
	await tap_key(KEY_E)
	await ticks(16)
	return check(pulse_rows().size()==1 and count_entitlement()==1
		and snapshot().get("active",{}).get(ACTIVE_FIELD)==BASIC,"actual E yields one sortie-local pulse without changing saved entitlement")

func _selected_menu_bounds() -> bool:
	var m := current_scene
	var start: Button = m.start_button
	var row: Button = get_button_named("Map_campaign")
	var previous: Button = m.mission_previous
	var summary: Label = m.selection_summary
	var title := str(m.entries[m.selected].title)
	var previous_rect := previous.get_global_rect()
	var choice_rect := _choice().get_global_rect()
	return check(row.get_global_rect().end.x <= previous_rect.position.x
		and choice_rect.end.y <= start.get_global_rect().position.y and not summary.visible,
		"short optional title, mission arrows, action and loadout do not overlap") \
		and check(m.title_label.text == str(m.entries[m.selected].menu_title).trim_suffix(" · 支线")
			and start.tooltip_text.contains(title) and row.tooltip_text.contains(title),
			"short display retains the full operation name in its tooltips")

func _run_loadout() -> bool:
	var visible_layout := _existing_menu()
	var m := current_scene
	if not check(not _choice_visible() and m.start_button.has_focus(),"ordinary opening focus still starts on existing Start"): return false
	if not await _select_optional(): return false
	if mode=="baseline-context":
		if not check(await click(get_button_named("Map_training")) and not _choice_visible(),
			"read-only old-menu geometry reference path reached training"): return false
		print("LOADOUT_CONTEXT_LAYOUT|",JSON.stringify(_existing_menu()))
		return true
	if mode=="hidden":
		return check(count_entitlement()==0 and not _choice_visible() and snapshot().get("active",{}).is_empty(),
			"real M6 unlock alone does not expose chooser without earned pulse")
	if not check(count_entitlement()==1 and _label_contains(LABEL_BASIC),"authentically earned side-only chooser defaults Basic"): return false
	if not _selected_menu_bounds(): return false
	if mode == "visual":
		if not await _capture("01-ridge-prep-basic.png"): return false
		if not check(await click(_choice()) and _label_contains(LABEL_PULSE),"actual visual route toggled to carry recovered Pulse"): return false
		if not _selected_menu_bounds(): return false
		if not await _capture("02-ridge-prep-pulse.png"): return false
		return await _launch_side(PULSE) and await _issue_and_equip()
	match mode:
		"old-confirmed","invalid-persisted":
			return await _launch_side(BASIC)
		"basic":
			if not await _launch_side(BASIC) or not await _basic_pickup():return false
			return await _restart_preserving(BASIC)
		"mouse":
			if not check(await click(_choice()) and _label_contains(LABEL_PULSE),"real pointer click changes explicit choice"): return false
			if not await _launch_side(PULSE) or not await _issue_and_equip(): return false
			return await _restart_preserving(PULSE)
		"keyboard":
			if not await _button_focus_chain(): return false
			return await _launch_side(PULSE) and await _issue_and_equip()
		"cancel":
			if not check(await click(_choice()) and _label_contains(LABEL_PULSE),"selected Pulse before cancellation"): return false
			if not await _immediate_cancel(): return false
			return await _launch_side(BASIC)
		"leave-context":
			if not check(await click(_choice()) and _label_contains(LABEL_PULSE),"selected Pulse before leaving side context"): return false
			var ok := await click(get_button_named("Map_training"))
			var next_layout := _existing_menu()
			var changes := {}
			for key in visible_layout:
				if visible_layout[key]!=next_layout.get(key): changes[key]=[visible_layout[key],next_layout.get(key)]
			print("LOADOUT_CONTEXT_LAYOUT|",JSON.stringify(next_layout))
			if not check(ok and not _choice_visible(),
				"returning to training hides choice and restores original menu geometry/focus modes",
				{"clicked":ok,"choice_visible":_choice_visible(),"mission":_selected(),"changed":changes}): return false
			if not check(await click(get_button_named("Map_campaign")) and _selected()==SIDE,
				"real carousel remembers prior selected side, not prior loadout"): return false
			return check(_label_contains(LABEL_BASIC) and snapshot().get("active",{}).is_empty(),
				"left-side pending choice cannot carry across contexts; returning starts Basic")
		_:
			return check(false,"unrecognized QA mode "+mode)

func run() -> void:
	root.size=VIEW
	if mode == "visual":
		if not check(not visual_dir.is_empty() and DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"loadout proof has display and writable image output"): finish(); return
		RenderingServer.render_loop_enabled = false
	if mode in ["old-confirmed","invalid-persisted"]:
		var reader := preload("res://scripts/campaign/sortie_service.gd").new()
		if not check(reader.open()==OK,"actual Store reads compatibility fixture"):finish();return
		var p: Dictionary = reader.snapshot()
		var a: Dictionary = p.get("active",{})
		var expected := (not a.has(ACTIVE_FIELD)) if mode=="old-confirmed" else str(a.get(ACTIVE_FIELD))=="legacy_unrecognized_prism"
		if not check(expected and a.get("mission_id")==SIDE and not reader.can_issue_ridge_pulse(str(a.get("id",""))),
			"old/unknown persisted selection cannot authorize a Pulse issue",{"active":a}):finish();return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal menu loaded"): finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign),"real campaign autoload"): finish();return
	if mode in ["old-confirmed","invalid-persisted"]:
		var result: Dictionary = campaign.get("receipt")
		if not check(campaign.get("recovered_open_sortie") and result.get("outcome")==("extracted" if mode=="old-confirmed" else "abandoned")
			and count_entitlement()==1 and snapshot().get("active",{}).is_empty(),
			"fresh ordinary menu recovers legacy/invalid history without auto deploy",{"receipt":result}):
			finish();return
	check(await _run_loadout(),"loadout case reached final gate")
	finish()
