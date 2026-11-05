extends SceneTree
var mission: Node3D
var out := "res://artifacts/field-run/preview"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out=arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	mission=load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	run.call_deferred()
func frames(n: int) -> void:
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func key(code: Key) -> void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=true
	Input.parse_input_event(event)
	await frames(1)
	event=InputEventKey.new();event.physical_keycode=code;event.pressed=false
	Input.parse_input_event(event)
func shot(name: String) -> void:
	root.get_texture().get_image().save_png(out+"/"+name+".png")
func run() -> void:
	await frames(30)
	shot("01_gameplay")
	await key(KEY_TAB);await frames(10);shot("02_inventory")
	await key(KEY_ESCAPE);await frames(10)
	Input.action_press("aim");await frames(24);shot("03_focus")
	Input.action_release("aim")
	await key(KEY_Q);await frames(20);shot("04_left_shoulder")
	await key(KEY_H);await frames(5);shot("05_guide")
	await key(KEY_H);await key(KEY_ESCAPE);await frames(10);shot("06_pause")
	quit()
