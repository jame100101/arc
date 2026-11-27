extends SceneTree
## Capture-only viewpoints. This does not run a campaign or modify world scenes.
const SHOTS := {
	"depot_yard": ["res://scenes/maps/depot_yard.tscn", Vector3(-10, 5.2, 11.4), Vector3(0.0, 1.65, -4)],
	"floodway": ["res://scenes/maps/floodway.tscn", Vector3(-19, 6.6, 12), Vector3(-8.5, 0.3, -2.2)],
}

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().size() != 1:
		quit(2)
		return
	var directory := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	for name in SHOTS:
		var shot: Array = SHOTS[name]
		if change_scene_to_file(shot[0]) != OK:
			quit(3)
			return
		await scene_changed
		for i in 12: await physics_frame
		var world := current_scene
		paused = true
		var actor := world.get_node("Player") as Node3D
		actor.hide()
		for layer in world.find_children("*", "CanvasLayer", true, false):
			layer.hide()
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.fov = 61.0
		camera.position = shot[1]
		camera.look_at(shot[2])
		camera.make_current()
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		if im.get_size() != Vector2i(1280, 720) or im.save_jpg(directory.path_join(name + ".jpg"), 0.88) != OK:
			quit(4)
			return
		paused = false
		print("LOBBY_CAPTURE | ", name)
	quit(0)
