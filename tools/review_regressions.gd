extends "res://tools/showcase.gd"
## Focused evidence for the fixes on merged PR #1. Uses the original character,
## original CameraRig, original course, original animation graph and real inputs.
var title_label: Label

func title(text: String) -> void:
	title_label.text = text
	print("REVIEW|" + text)

func _run() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(815, 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05,0.06,0.07,0.9)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel",style)
	layer.add_child(panel)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size",18)
	panel.add_child(title_label)
	title("PR #1 / Original white mannequin\n01  Camera vs stacked crates")
	await place(Vector3(-2.05,0.02,-38.2),0)
	cam(Vector3.ZERO)
	rig.pitch = deg_to_rad(20)
	await frames(0.5)
	await shot("camera_stacked_crate_blocked")
	print("CAMERA_PROP|boom=%.3f obstructed=%s" % [rig._cur_dist,rig.last_obstructed])
	await frames(0.8)
	orbit_rate = 0.7
	await frames(1.2)
	orbit_rate = 0
	await frames(0.5)
	await shot("camera_prop_recovery")

	title("PR #1 / Original animation system\n02  Slide into low ceiling")
	await place(Vector3(L.TUNNEL_X,0.02,L.TUNNEL_Z0+4),0)
	rig.pitch = deg_to_rad(-12)
	move_world = Vector3.FORWARD
	Input.action_press("sprint")
	await frames(0.65)
	await tap("crouch_toggle")
	await frames(0.35)
	await shot("slide_tunnel_camera")
	await frames(0.7)
	release_all()
	await frames(0.4)
	await shot("tunnel_safe_crouch_exit")

	title("PR #1 / Original mantle action\n03  R cancels buffered actions")
	await place(Vector3(L.MANTLE_X,0.02,L.MANTLE_Z+1),0)
	cam(Vector3(2.6,0.8,1.4),1.1,48)
	move_world = Vector3.FORWARD
	await frames(0.35)
	await tap("jump")
	await wait_state("MANTLE",0.35)
	await frames(0.15)
	await shot("mantle_before_reset")
	Input.action_press("jump")
	await frames(0.0334)
	var reset := InputEventKey.new()
	reset.physical_keycode = KEY_R
	reset.pressed = true
	Input.parse_input_event(reset)
	release_all()
	cam(Vector3.ZERO)
	await frames(0.5)
	reset = InputEventKey.new()
	reset.physical_keycode = KEY_R
	reset.pressed = false
	Input.parse_input_event(reset)
	await shot("reset_no_queued_jump")
	print("RESET|kind=%d jump_buffer=%.3f state=%s vy=%.3f" % [pc.traverse_kind,pc.jump_buffer,pc.get_state_name(),pc.velocity.y])
	await frames(1)
	var f := FileAccess.open(shots_dir + "/shots.log",FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	quit()
