extends SceneTree
var camera: Camera3D
var sk: Skeleton3D
var ap: AnimationPlayer
const Upper = preload("res://scripts/game/armor_upper_visual.gd")
func _initialize(): run.call_deferred()
func snap(label: String, position: Vector3, target: Vector3, fov: float = 35.0):
 camera.position=position
 camera.look_at(target)
 camera.fov=fov
 for i in 14: await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://../qa/upper/"+label+".png")
 print("SAVED|",label)
func pose(name: String, moment: float):
 ap.play(name)
 ap.seek(moment,true)
 ap.pause()
 for i in 3: await process_frame
func run():
 root.size=Vector2i(1600,900)
 var world=Node3D.new();root.add_child(world);current_scene=world
 var env=WorldEnvironment.new();world.add_child(env)
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("313c47")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("d6e3e7");env.environment.ambient_light_energy=.65
 var light=DirectionalLight3D.new();world.add_child(light);light.rotation_degrees=Vector3(-36,-28,0);light.light_energy=1.7
 var character=load("res://assets/characters/ubc_male/ubc_male.scn").instantiate();world.add_child(character)
 sk=character.get_node("Armature/Skeleton3D")
 for slot in ["helmet","glove_l","glove_r"]:
  var parts=Upper.parts(slot)
  for bone in parts:
   var node=parts[bone]
   var idx=sk.find_bone(bone)
   assert(idx>=0)
   var attachment=BoneAttachment3D.new();sk.add_child(attachment);attachment.bone_name=bone
   attachment.add_child(node);node.transform=sk.get_bone_global_rest(idx).affine_inverse()
 ap=AnimationPlayer.new();world.add_child(ap);ap.root_node=ap.get_path_to(character)
 ap.add_animation_library("",load("res://assets/animations/ual_clips.res"))
 camera=Camera3D.new();world.add_child(camera);camera.current=true
 for i in 20: await process_frame
 await pose("tpose",0.0)
 await snap("helmet_front",Vector3(.65,1.80,1.7),Vector3(0,1.66,0),25)
 await snap("helmet_back",Vector3(.65,1.85,-1.7),Vector3(0,1.67,0),25)
 await snap("helmet_close_front",Vector3(.65,1.80,1.7),Vector3(0,1.66,0),25)
 await snap("glove_rest",Vector3(.78,2.4,.3),Vector3(.71,1.46,-.06),25)
 for data in [["idle",.3],["crouch_idle",.4],["roll",.65],["jump_air",.3]]:
  await pose(data[0],data[1])
  await snap("pose_"+data[0],Vector3(2.7,1.65,4.2),Vector3(0,1.0,0),35)
  if data[0]=="roll":
   var head=sk.get_bone_global_pose(sk.find_bone("Head")).origin
   await snap("detail_"+data[0],head+Vector3(1.4,.8,2.0),head,35)
  else:
   await snap("detail_"+data[0],Vector3(1.7,1.8,2.8),Vector3(0,1.3,0),35)
 world.queue_free()
 for i in 3: await process_frame
 quit()
