extends "res://tools/showcase.gd"
## Close inspection of the unchanged UBC white mesh under the new hand layer.
func _run() -> void:
	main.get_node("HUD").hide()
	icam.cull_mask = 1
	for item in [["Crate2","low_crate_open_palms"],["Crate5","heavy_crate_open_palms"],["Crate1","stacked_crate_open_palms"]]:
		var crate: Node3D = main.get_node("Props/"+item[0])
		var c0 := crate.global_position
		await place(c0+Vector3(0,0.02-c0.y,2),0)
		cam(Vector3(2.6,1.8,1.4),0.9,48)
		move_world = Vector3.FORWARD
		await frames(1.6)
		# Follow the actual final-pose wrists, not a guessed contact location.
		icam.fov = 45
		icam_on = false
		icam.make_current()
		for i in 4:
			await process_frame
			var hands: Vector3 = (anim.get_final_bone_world("hand_l")+anim.get_final_bone_world("hand_r"))*0.5
			icam.global_position = hands+Vector3(0.65,0.70,0.55)
			icam.look_at(hands,Vector3.UP)
			await RenderingServer.frame_post_draw
		await shot(item[1])
		release_all()
		await frames(0.4)
	quit()
