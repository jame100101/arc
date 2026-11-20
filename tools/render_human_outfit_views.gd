extends SceneTree
func _initialize():run.call_deferred()
func ticks(n:int):
 for i in n:await physics_frame;await process_frame
func run():
 preload('res://scripts/player/appearance_catalog.gd').choose('human')
 var world=Node3D.new();root.add_child(world);current_scene=world
 var ground=StaticBody3D.new();world.add_child(ground);var cs=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3(20,.2,20);cs.shape=box;cs.position.y=-.1;ground.add_child(cs)
 var pc=load('res://scenes/player.tscn').instantiate();world.add_child(pc);pc.position=Vector3(0,.05,0)
 await ticks(35)
 pc.get_node('CameraRig').set_process(false)
 var camera=Camera3D.new();world.add_child(camera);camera.current=true
 var light=DirectionalLight3D.new();world.add_child(light);light.rotation_degrees=Vector3(-35,-30,0);light.light_energy=1.0
 var env=WorldEnvironment.new();world.add_child(env);env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.18,.20,.23);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=.65
 root.size=Vector2i(640,640);DirAccess.make_dir_recursive_absolute('res://.audit/human-outfit')
 for mode in ['idle','crouch']:
  if mode=='crouch':Input.action_press('crouch');await ticks(30)
  for angle in [0,90,180,270]:
   var a=deg_to_rad(float(angle));camera.position=Vector3(sin(a)*2.6,1.25,cos(a)*2.6);camera.look_at(Vector3(0,.95,0));camera.make_current()
   await process_frame;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png('res://.audit/human-outfit/%s-%d.png'%[mode,angle])
 Input.action_release('crouch');print('HUMAN_VIEWS_DONE');quit()
