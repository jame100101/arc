extends SceneTree
var mission:Node3D
func _initialize(): run.call_deferred()
func run():
 root.size=Vector2i(1600,900)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 for i in 30: await process_frame
 mission.armor.equip_from(mission.armor.targets[0])
 var camera:=Camera3D.new();mission.add_child(camera);camera.current=true
 for data in [["front",Vector3(2.5,1.5,9.5)],["back",Vector3(-2.5,1.5,14.5)],["side",Vector3(3,1.4,12)]]:
  camera.position=data[1];camera.look_at(Vector3(0,1.15,12));camera.fov=35
  for i in 8: await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://../frames/inspection_"+data[0]+".png")
 quit()
