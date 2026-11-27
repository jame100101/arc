extends "res://tests/test_normal_sortie.gd"
const TRAINING := "res://scenes/field_run.tscn"
var rendered:=false
var section:="setup"
var rows: Array[Dictionary]=[]
var count:=0
var animator:Node
var camera:Camera3D

func xyz(v:Vector3)->Array:
	return [v.x,v.y,v.z]

func step(n:=1) -> void:
	for i in n:
		await ticks()
		if section=="setup": continue
		var shot:=-1
		if rendered and count % 3 == 0:
			RenderingServer.force_draw()
			var frame:=root.get_texture().get_image()
			shot=count/3
			if frame.save_png("%s-%04d.png" % [output,shot])!=OK:
				failures.append("PNG failed")
		rows.append({"section":section,"sample":count,"pose":player.get_state_name(),"cam":xyz(camera.global_position),
			"player":xyz(player.global_position),"root":xyz(animator._final_xf.origin),"left_foot":xyz(animator.get_final_bone_world("foot_l")),
			"right_foot":xyz(animator.get_final_bone_world("foot_r")),"planted":animator.foot_ik.planted.duplicate(),"shot":shot})
		count+=1

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	if rendered: RenderingServer.render_loop_enabled=false
	root.size=Vector2i(1280,800)
	change_scene_to_file(MENU)
	if not await wait_scene(MENU) or not await click(current_scene.find_child("Map_training",true,false)) or not await click(current_scene.start_button) or not await wait_scene(TRAINING):
		quit(2);return
	mission=current_scene
	player=mission.get_node("Player")
	animator=player.get_node("Model")
	camera=player.get_node("CameraRig").get_camera()
	await ticks(26)
	if not await move_to(Vector3(0,0,3.0),"west side of east wall",0.19) or not await move_to(Vector3(5.4,0,1.15),"stair foot",0.19):
		quit(2);return
	await ticks(15)
	section="up"
	await step(8)
	push_key(KEY_W,true)
	for i in 180:
		await step()
		if player.global_position.z < -3.5: break
	push_key(KEY_W,false)
	await step(14)
	check(player.global_position.y>1.49 and player.global_position.z<-3.5,"W reaches actual stair landing")
	section="down"
	await step(8)
	push_key(KEY_S,true)
	for i in 180:
		await step()
		if player.global_position.z > 0.96: break
	push_key(KEY_S,false)
	await step(18)
	check(player.global_position.y<0.02 and player.global_position.z>0.96,"S returns to original lower floor")
	check(not rows.any(func(r:Dictionary)->bool:return r.pose=="MANTLE" or r.pose=="VAULT"),"Stairs, not a traverse animation")
	var f:=FileAccess.open(output+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"driver":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"rows":rows,"failures":failures,"checks":evidence}))
	f.close()
	quit(0 if failures.is_empty() else 1)
