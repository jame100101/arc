extends SceneTree
var out := "res://../frames/melee-pose"
func _initialize(): run.call_deferred()
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="): out=arg.trim_prefix("--out=")
 DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(1280,960)
 var world:=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();world.add_child(env)
 env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("101b28")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("a4c7df");env.environment.ambient_light_energy=0.8
 var sun:=DirectionalLight3D.new();world.add_child(sun);sun.rotation_degrees=Vector3(-35,-25,0);sun.light_energy=1.8
 var fill:=DirectionalLight3D.new();world.add_child(fill);fill.rotation_degrees=Vector3(-10,160,0);fill.light_color=Color("72c7e3");fill.light_energy=1.0
 var model:=CharacterAnimator.new();world.add_child(model);model.rotation.y=PI;model.set_process(false)
 var Visual=load("res://scripts/game/armor_visual.gd")
 for slot in ["chest","helmet","shoulder_l","shoulder_r","glove_l","glove_r","belt","legs","boots"]:
  var piece:Node3D=Visual.create_slot_equipped(model.skeleton,slot);piece.visible=true
 var camera:=Camera3D.new();world.add_child(camera);camera.current=true;camera.fov=40
 var caption:=Label.new();root.add_child(caption);caption.position=Vector2(22,18);caption.add_theme_font_size_override("font_size",19)
 var cases=[["sword_1h_idle","sword",false,false,"idle",0.0],["sword_2h_idle","sword",true,false,"idle",0.0],["sword_2h_wind","sword",true,false,"windup",1.0],["sword_2h_cut","sword",true,false,"attack",0.5],["sword_2h_finish","sword",true,false,"attack",1.0],["axe_1h_idle","axe",false,false,"idle",0.0],["axe_2h_wind","axe",true,false,"windup",1.0],["axe_2h_cut","axe",true,false,"attack",0.5],["spear_idle","spear",false,false,"idle",0.0],["spear_thrust","spear",false,false,"attack",0.8],["shield_block","sword",false,true,"block",0.0],["sword_2h_guard","sword",true,false,"block",0.0],["crouch_sword_2h_cut","sword",true,false,"attack",0.65,"crouch_walk"],["crouch_sword_2h_return","sword",true,false,"recovery",0.5,"crouch_walk"]]
 for data in cases:
  caption.text="GODOT 4.6.3 | ARMORED POSE FIXTURE | "+str(data[0])+"\nSoftware render (Mesa llvmpipe). Scripted pose, not live-input gameplay.\nOriginal procedural weapons and upper-body IK on Quaternius UBC."
  if data.size()>6:
   model.anim_tree.active=false;model.anim_player.play(data[6])
  model.melee_pose.set_combat_state(data[1],data[2],data[3],data[4],data[5],true)
  camera.position=Vector3(2.4,1.8,3.8);camera.look_at(Vector3(0,1.25,0.25))
  for i in 12:
   if data.size()>6:model.anim_player.advance(0.016)
   else:model.anim_tree.advance(0.016)
   await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(out+"/"+data[0]+".png")
  if data[0] in ["sword_2h_idle","shield_block","spear_thrust"]:
   camera.position=Vector3(0.65,1.65,1.75);camera.look_at(Vector3(-0.03,1.37,0.25));camera.fov=32
   for i in 3: await process_frame
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(out+"/"+data[0]+"_grip.png")
   camera.fov=40
 quit()
