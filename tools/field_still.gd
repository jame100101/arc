extends SceneTree
var out := "res://artifacts/field-run/still"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	root.add_child(load("res://scenes/field_run.tscn").instantiate())
	run.call_deferred()
func run() -> void:
	for i in 12:
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/gameplay.png")
	quit()
