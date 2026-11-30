extends CanvasLayer
## Presentation only. The campaign still checks its durable receipt and deploys
## through the destination world's ordinary bind path, not through the overlay.
signal failed
const Catalog = preload("res://scripts/campaign/mission_catalog.gd")
const Ink := Color("#101a20")
var busy := false
var _shade: ColorRect
var _title: Label
var _path := ""
var _next := ""
var _previous: Node
var _pause_on_arrival := false

func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_process_input(false)
	get_window().focus_exited.connect(_remember_focus_loss)
	_shade = ColorRect.new()
	_shade.color = Ink
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_title = Label.new()
	_title.add_theme_font_override("font", preload("res://assets/ui/NotoSansSC.otf"))
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color("#e0eae7"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(_title)
	_shade.hide()

func advance(world: Node, title: String) -> bool:
	if busy or not is_instance_valid(world):
		return false
	var next: String = ArcCampaign.settlement_successor(world)
	var path := Catalog.scene_for(next)
	if path.is_empty() or ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return false
	busy = true
	_pause_on_arrival = false
	_previous = world
	_next = next
	_path = path
	_title.text = title
	_shade.modulate.a = 0.0
	_shade.show()
	set_process_input(true)
	var from := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	from.tween_property(_shade, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE)
	from.tween_callback(func(): set_process(true))
	return true

func _remember_focus_loss() -> void:
	# The outgoing settlement is already paused: retain focus loss until
	# the next scene takes over the existing explicit resume menu.
	if busy:
		_pause_on_arrival = true

func _input(_event: InputEvent) -> void:
	if busy:
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	var state := ResourceLoader.load_threaded_get_status(_path)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	if state != ResourceLoader.THREAD_LOAD_LOADED:
		_reveal(true)
		return
	var packed := ResourceLoader.load_threaded_get(_path) as PackedScene
	if packed == null or not is_instance_valid(_previous) or ArcCampaign.settlement_successor(_previous) != _next:
		_reveal(true)
		return
	ArcCampaign.arm_launch(packed.resource_path, _next)
	var tree := get_tree()
	if tree.change_scene_to_packed(packed) != OK:
		ArcCampaign.disarm_launch()
		_reveal(true)
		return
	await tree.scene_changed
	# Keep the paused source paused through the animation. Don't unpause a
	# rejected destination: its existing load/deployment error UI owns recovery.
	var destination := tree.current_scene
	# Pine installs collision and binds after its initial physics frames.
	# scene_changed means the root exists, not that the destination is playable.
	while is_instance_valid(destination) and tree.current_scene == destination:
		var controls := destination.get_node_or_null("FieldControls")
		if ArcCampaign.owns(destination) and bool(destination.get("ready_for_play")):
			# Pausing also pauses CameraRig._process. Prime the real chase pose
			# while fully covered, or its authored origin flashes into view.
			if is_instance_valid(controls) and is_instance_valid(controls.camera):
				var camera: CameraRig = controls.camera
				var enabled := camera.input_enabled
				camera.set_input_enabled(false)
				camera.update_rig(1.0 / 60.0)
				camera.set_input_enabled(enabled)
			_reveal(false, destination)
			return
		if not is_instance_valid(controls) or controls.menu_open:
			break
		await tree.process_frame
	_reveal(false)

func _reveal(load_failed: bool, destination: Node = null) -> void:
	_previous = null
	_path = ""
	_next = ""
	_title.text = ""
	var into := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	into.tween_property(_shade, "modulate:a", 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	await into.finished
	_shade.hide()
	var pause_on_arrival := _pause_on_arrival
	_pause_on_arrival = false
	busy = false
	set_process_input(false)
	if is_instance_valid(destination) and get_tree().current_scene == destination:
		var controls := destination.get_node_or_null("FieldControls")
		if is_instance_valid(controls) and not controls.menu_open:
			destination.cancel_interaction()
			if pause_on_arrival:
				controls.set_menu_open(true)
				return
			# Synchronize held inputs before physics resumes, as on pause resume.
			var actor = controls.player
			if is_instance_valid(actor):
				for action in actor.EDGE_ACTIONS:
					actor._prev_pressed[action] = Input.is_action_pressed(action)
			get_tree().paused = false
	if load_failed:
		failed.emit()
