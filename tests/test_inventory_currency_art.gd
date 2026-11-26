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
	var native := bool(cli.has("--native"))
	for node in canvas.get_children():
		if node is Label and node.text in ["示例","—"]:
			labels.append([node.text,_bounds(canvas,node)])
		var legacy: bool = node is TextureRect and node.texture is AtlasTexture and node.texture.region.position.y==896.0
		if (native and str(node.name).begins_with("CurrencyCounter")) or (not native and legacy):
			rows.append(_bounds(canvas,node))
			check(node.mouse_filter==Control.MOUSE_FILTER_IGNORE,"art never consumes input")
		if native: check(not legacy,"no leftover currency atlas crop")
	var seen := {}
	for b: Array in rows: seen[b[1]]=int(seen.get(b[1],0))+1
	check(rows.size()==12 and seen.size()==4 and seen.values().all(func(x):return x==3),"12 icons in four original rows")
	check(not bag.items.is_empty(),"original sample items still available")
	for row: Dictionary in bag.items:
		if not row.has("weapon_id") and not row.has("field_id"):
			slots.append([row.name,str(row.cell),str(row.span),row.amount])
	check(slots.size()==23,"unchanged seeded sample items")
	if DisplayServer.get_name()!="headless":
		RenderingServer.force_draw()
		await process_frame
		RenderingServer.force_draw()
		var img := root.get_texture().get_image()
		check(img!=null and img.get_size()==res,"actual rendered resolution")
		if img!=null: check(img.save_png(str(cli["--dest"])+".png")==OK,"image saved")
	var out:=FileAccess.open(str(cli["--dest"])+".json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"driver":DisplayServer.get_name(),
		"labels":labels,"size":str(res),"rects":rows,"items":slots,"failures":failures},"  "))
	out.close()
	for e in failures:push_error(e)
	quit(0 if failures.is_empty() else 1)
