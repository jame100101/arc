extends SceneTree
## Single-point visual regression after pickup-toast event-order correction.
## Position is an explicit fixture; acquisition itself uses held E input.
var failures:=0
func _initialize() -> void:run.call_deferred()
func frames(n:int) -> void:
	for i in n:await physics_frame;await process_frame
func run() -> void:
	root.size=Vector2i(1280,720)
	var scene:Node3D=load("res://scenes/field_run.tscn").instantiate();root.add_child(scene);current_scene=scene
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await frames(8);scene.player.teleport(Vector3(-2,0.04,14.0),PI);await frames(10)
	Input.action_press("interact");await frames(85);Input.action_release("interact");await frames(3)
	var hud:Node=scene.get_node("HUD")
	var ok:bool=hud._toast.contains("裂光剑") and hud._toast_remaining>0
	print(("PASS|" if ok else "FAIL|")+"Rendered pickup confirmation survives committed event")
	if not ok:failures+=1
	ok=scene.melee.main_hand=="sword"
	print(("PASS|" if ok else "FAIL|")+"Confirmation agrees with actual equipped weapon")
	if not ok:failures+=1
	if DisplayServer.get_name()!="headless":
		var label:=Label.new();label.text="UI REGRESSION | SOFTWARE RENDER | POSITION FIXTURE + REAL E INPUT";label.position=Vector2(360,20);label.add_theme_font_size_override("font_size",13);root.add_child(label)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../qa/feedback_pickup.png")
		for down in [true,false]:
			var event:=InputEventKey.new();event.physical_keycode=KEY_H;event.keycode=KEY_H;event.pressed=down;Input.parse_input_event(event);await frames(2)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://../qa/feedback_controls.png")
	print("FEEDBACK_RENDER|failures=",failures);quit(failures)
