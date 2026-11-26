extends "res://tests/test_field_instruments.gd"
## Fixed-position visual diagnostic in the actual course scene, not a playthrough.
func run() -> void:
	root.size = Vector2i(1280,720)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="): output=arg.trim_prefix("--frames=")
	DirAccess.make_dir_recursive_absolute(output)
	if DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=false
	mission=load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene=mission
	await physics(16)
	hud=mission.get_node("HUD")
	var inst:RefCounted=hud._instruments
	var samples:Array = []
	for spot in [mission._targets[0].point, mission._targets[-1].point, mission.EXIT_CENTER]:
		await place(spot+Vector3(1.6,0,1.5))
		var rows:Array=inst.live_markers(mission.get_ui_state())
		var png:="view-%d"%samples.size()
		await capture(png)
		samples.append({"view":png,"markers":rows.map(func(row):return {"id":row.id,"kind":row.kind,"position":str(row.position)})})
	var f:=FileAccess.open(output.path_join("markers.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(samples,"  "))
	f.close()
	quit(0 if failures == 0 else 1)
