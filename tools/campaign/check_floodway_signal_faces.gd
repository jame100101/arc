extends "res://tests/test_floodway_input.gd"
## Measures the existing lenses before/after the isolated phase glyph overlay.
const LOOK=preload("res://tests/pine_survey_route.gd")
var trace: Array[Dictionary] = []
var rendered:=false
var renderer_name:=""
var prior:= {}

func save_frame(label:String) -> bool:
	if not rendered:return true
	RenderingServer.force_draw()
	var img:=root.get_texture().get_image()
	return check(img!=null and img.get_size()==VIEW and img.save_png(output.get_base_dir().path_join(label+".png"))==OK,"same view native frame "+label)

func pair(bank:String,phase_id:String,wanted:String,late:=false) -> bool:
	if not await _wait_phase(phase_id,0.85 if late else 0.30):return false
	if late:
		for i in 200:
			if _remaining()<0.42:break
			await frames()
	var marker:Label3D=mission.get_node("PhaseSignal"+bank+"/PhaseMark")
	var other:Label3D=mission.get_node("PhaseSignal"+("North" if bank=="South" else "South")+"/PhaseMark")
	if not check(marker.text==wanted and other.text==wanted and _phase()==phase_id,"both faces reflect native phase "+phase_id):return false
	var remaining:=_remaining()
	var current_height:float=mission.get_node("RunoffSurface").position.y
	var cam:=root.get_camera_3d()
	var px:=cam.unproject_position(marker.global_position)
	if not check(not cam.is_position_behind(marker.global_position) and Rect2(Vector2.ZERO,Vector2(VIEW)).has_point(px),"visible lens is in original viewport"):return false
	var label:=bank.to_lower()+"-"+phase_id
	var active:Dictionary=mission.get_ui_state()
	paused=true
	await frames(2)
	var transform_before:=cam.global_transform
	marker.hide()
	await frames(2)
	if not await save_frame(label+"-original"):return false
	marker.show()
	await frames(2)
	if not await save_frame(label+"-glyph"):return false
	var match_pose:=cam.global_transform.is_equal_approx(transform_before)
	paused=false
	trace.append({"bank":bank,"phase":phase_id,"remaining":remaining,"water_y":current_height,"symbol":wanted,
		"target":active.target_label,"phase_detail":active.objective_detail,"px":[px.x,px.y]})
	return check(match_pose and snapshot()==prior,"same camera and original campaign state")

func sample(bank:String,position:Vector3) -> bool:
	if not await move_to(position,bank+" approach",0.26):return false
	var lens:Label3D=mission.get_node("PhaseSignal"+bank+"/PhaseMark")
	await LOOK.aim_at(self,lens.global_position,18)
	prior=snapshot()
	return await pair(bank,"dry","O") and await pair(bank,"rising","!") and await pair(bank,"wet","X",true)

func finish() -> void:
	paused=false
	for k:Key in keys.keys():push_key(k,false)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"rendered":rendered,"renderer":renderer_name,"cases":trace,"failures":failures,"checks":evidence},"  "))
	f.close()
	print("SIGNAL_AB|",trace.size(),"|",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	renderer_name=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=VIEW
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"world reached from actual menu"):finish();return
	campaign=root.get_node("ArcCampaign")
	if not await _deploy():finish();return
	prior=snapshot()
	if mode != "north" and not await sample("South",Vector3(7.9,0,9.8)):finish();return
	if mode == "south":finish();return
	# Travel the established high-bridge ground route to the north without
	# manipulating the actor or clock; checkpoint state naturally gains one crossing.
	for pos:Vector3 in [Vector3(7.9,0,12),Vector3(WEST_X,0,12),Vector3(WEST_X,0,4.7),
		Vector3(WEST_X,0,0),Vector3(WEST_X,0,-4.7),Vector3(WEST_X,0,-12.0),Vector3(0,0,-12.0),Vector3(8.1,0,-12.0)]:
		if not await move_to(pos,"normal walk to north bank",0.29):finish();return
	prior=snapshot()
	if not await sample("North",Vector3(8.1,0,-9.8)):finish();return
	finish()
