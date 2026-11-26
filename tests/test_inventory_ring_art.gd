extends SceneTree
## A/B QA: normal Tab in the real training scene. No invented balances.
var failures: Array[String] = []
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func wait(n: int) -> void:
	for i in n: await process_frame

func _bounds(canvas: Control, node: Control) -> Array:
	var r := node.get_global_rect()
	return [roundi(r.position.x*100.0),roundi(r.position.y*100.0),roundi(r.size.x*100.0),roundi(r.size.y*100.0)]

func run() -> void:
	var cli := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=",true,1)
		if kv.size()==2: cli[kv[0]]=kv[1]
	var res := Vector2i(1280,int(cli.get("--height","800")))
	root.size=res
	RenderingServer.render_loop_enabled=false
	var game: Node = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await wait(45)
	for down in [true,false]:
		var tab := InputEventKey.new()
		tab.keycode=KEY_TAB
		tab.physical_keycode=KEY_TAB
		tab.pressed=down
		Input.parse_input_event(tab)
		await wait(3)
	await wait(12)
	var bag: Control = game.get_node("HUD").get("_inventory")
	var canvas: Control = bag.get("canvas")
	check(paused and bag.is_visible_in_tree(), "Tab opens and pauses real inventory")
	var rows := []
	var slots := []
	var labels := []
	var groups := []
	var native := bool(cli.has("--native"))
	check(bag.get("armor_slots").size()==9 and bag.get("weapon_slots").size()==2,"live slots unchanged")
	var baseline_state: Dictionary = game.get_ui_state()
	for ring: String in ["Ruby","Aqua"]:
		var button := canvas.get_node("Equipment_"+ring+"_ring") as Button
		var slot_rect := _bounds(canvas,button)
		rows.append(slot_rect)
		var art: Control = button.get_node_or_null("OriginalSampleRing")
		if not native:
			for kid in button.get_children():
				if kid is TextureRect: art=kid;break
		check(art!=null and _bounds(canvas,art)==slot_rect and art.mouse_filter==Control.MOUSE_FILTER_IGNORE,"noninteractive original artwork bounds: "+ring)
		check(button.tooltip_text.contains("示例装备"),"example tooltip retained: "+ring)
		var tag: Label
		for kid in button.get_children():
			if kid is Label and kid.text=="示例": tag=kid;break
		check(tag!=null,"existing example label: "+ring)
		if tag: labels.append([tag.text,_bounds(canvas,tag)])
		# Keep this off the screenshot: both buttons still route to example details.
		button.pressed.emit()
		var shown: String = bag.get("selected_info").text
		check(shown.contains(ring+" ring") and shown.contains("不计入"),"example click remains informational: "+ring)
		groups.append(shown)
	check(game.get_ui_state()==baseline_state,"example selection cannot change game state")
	bag.select_item(0)
	for row: Dictionary in bag.items:
		if not row.has("weapon_id") and not row.has("field_id"):
			slots.append([row.name,str(row.cell),str(row.span),row.amount])
	check(slots.size()==23,"unchanged seeded grid")
	if DisplayServer.get_name()!="headless":
		RenderingServer.force_draw()
		await process_frame
		RenderingServer.force_draw()
		var img := root.get_texture().get_image()
		check(img!=null and img.get_size()==res,"actual rendered resolution")
		if img!=null: check(img.save_png(str(cli["--dest"])+".png")==OK,"image saved")
	var out:=FileAccess.open(str(cli["--dest"])+".json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"driver":DisplayServer.get_name(),
		"labels":labels,"size":str(res),"rects":rows,"items":slots,"example_details":groups,"failures":failures},"  "))
	out.close()
	for e in failures:push_error(e)
	quit(0 if failures.is_empty() else 1)
