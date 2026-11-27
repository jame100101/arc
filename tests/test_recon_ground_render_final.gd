extends "res://tests/test_normal_sortie.gd"
## Real M1 from the menu; one diagnostic camera only after recon defeat.
## Pre-fix reference replays the held candidate's cosmetic height, same instant.
var take := ""
var comparison_done := false
func run() -> void:
	if DisplayServer.get_name()=="headless" or mode!="verify_recon" or output.is_empty():
		quit(2); return
	take=output.get_base_dir().path_join("stills")
	if DirAccess.make_dir_absolute(take)!=OK:
		quit(2); return
	RenderingServer.render_loop_enabled=false
	await super.run()

func check(condition: bool, description: String, detail: Dictionary={}) -> bool:
	var passed:=super.check(condition,description,detail)
	if passed and description.begins_with("raw LMB fired actual rifle rays"):
		_compare()
	return passed

func _compare() -> void:
	var guard:Node3D=mission.recon_guard
	var body:Node3D=guard.get("_body_visual")
	var actor_xf:=guard.global_transform
	var settled:=body.position
	var origin:=guard.global_position
	var eye:=origin+guard.global_basis*Vector3(2.1,0.88,-3.0)
	var camera:=Camera3D.new()
	camera.fov=44.0
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.transform=mission.global_transform.affine_inverse()*Transform3D(
		Basis.looking_at(origin+Vector3.UP*.29-eye),eye)
	var original:=root.get_camera_3d()
	mission.add_child(camera)
	camera.make_current()
	camera.reset_physics_interpolation()
	camera.force_update_transform()
	# The two samples are the same frozen simulation instant. The diagnostic
	# visual branch bypasses interpolation so immediate draws see each pose.
	paused=true
	body.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	var gap_before:=.25-settled.y
	body.position.y=.25
	_refresh_visual(body)
	await process_frame
	_draw("01-held-height")
	body.position=settled
	_refresh_visual(body)
	await process_frame
	_draw("02-grounded")
	if is_instance_valid(original): original.make_current()
	camera.queue_free()
	super.check(guard.global_transform==actor_xf and body.position==settled and gap_before>0.10 and gap_before<0.22,
		"same pose and camera; original actor unchanged and grounded result restored",
		{"visual_offset":-gap_before,"actor":str(origin),"camera":str(eye)})
	comparison_done=true

func _refresh_visual(body: Node3D) -> void:
	body.force_update_transform()
	body.reset_physics_interpolation()
	for piece: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		piece.force_update_transform()
		piece.reset_physics_interpolation()

func finish() -> void:
	for i in 10:
		if comparison_done or not failures.is_empty(): break
		await process_frame
	super.check(comparison_done,"rendered frozen comparison finished")
	super.finish()

func _draw(label: String) -> void:
	RenderingServer.force_draw()
	var img:=root.get_texture().get_image()
	super.check(img!=null and img.get_size()==Vector2i(1280,720)
		and img.save_png(take.path_join(label+".png"))==OK,"actual game view "+label)
