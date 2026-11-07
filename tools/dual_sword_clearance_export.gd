extends SceneTree
## Bounded, real 60-Hz final-pose fixture for two independent swords.
const Catalog=preload("res://scripts/game/melee_catalog.gd")
var model:CharacterAnimator
var pc:PlayerController
var snapshots:=0
var clock_s:=0.0
var rows:Array=[]
var clip:="idle"
var initial_sources:Dictionary={}
func _initialize():run.call_deferred()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func xf(t:Transform3D)->Array:return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]
func gather(node:Node3D,t:Transform3D,bone:int,label:String,result:Array):
 t=t*node.transform
 if node is MeshInstance3D and node.mesh:
  var v:Array=[]
  for p in node.mesh.get_faces():v.append(vec(t*p))
  result.append({"label":label,"bone":bone,"vertices":v,"mesh_name":str(node.name),"part_child_index":node.get_index()})
 for child in node.get_children():
  if child is Node3D:gather(child,t,bone,label,result)
func source_hashes()->Dictionary:
 var result:Dictionary={}
 for dirpath in ["scripts/player","scripts/game","tools"]:
  for name in DirAccess.get_files_at("res://"+dirpath):
   if name.ends_with(".gd") and (dirpath!="tools" or name=="dual_sword_clearance_export.gd"):
    var path:String=dirpath+"/"+name;result[path]=FileAccess.get_sha256("res://"+path)
 for name in ["twohand_fullbody.res","melee_cc0.res","ual_clips.res"]:result["assets/animations/"+name]=FileAccess.get_sha256("res://assets/animations/"+name)
 return result
func advance_pose(phase:String,p:float,combo:int,enabled:bool):
 model._pc=pc if not enabled else null
 model.p_speed={"idle":0.0,"walk":2.0,"jog":4.0,"sprint":7.0,"crouch_idle":0.0,"crouch_walk":1.0}[clip]
 pc.velocity=Vector3(0,0,model.p_speed)
 model.skeleton.reset_bone_poses()
 model.anim_player.play(clip)
 model.anim_player.seek(fmod(clock_s,model.anim_player.get_animation(clip).length),true)
 model.melee_pose.set_combat_state("sword",false,false,phase,p,enabled,true,combo,combo>0,0.18 if combo>0 else 0.0,true,"r" if combo%2==0 else "l",combo-1)
 var before:=snapshots
 model.skeleton.advance(1.0/60.0)
 await process_frame
 assert(snapshots==before+1,"Fresh final skeleton pose required")
 assert(model._final_pose.size()==model.skeleton.get_bone_count())
 clock_s+=1.0/60.0
func save_row(phase:String,p:float,combo:int,enabled:bool,stage:String,step:int):
 var poses:Array=[]
 for t in model._final_pose:poses.append(xf(t))
 var weapons:Dictionary={}
 for side in ["r","l"]:
  var weapon:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.get("off_weapon")
  assert(is_instance_valid(weapon),"Second actual sword must exist")
  var markers:Dictionary={}
  for name in ["GripRight","GripLeft","Base","Tip"]:
   markers[name]=vec(weapon.transform*(weapon.get_node(name) as Node3D).position)
  weapons[side]={"transform":xf(weapon.transform),"visible":weapon.visible,"instance_id":weapon.get_instance_id(),"markers_skeleton_space":markers,"getter_tip_world":vec(model.melee_pose.get_weapon_tip_world(side)),"getter_base_world":vec(model.melee_pose.get_weapon_base_world(side))}
 rows.append({"clip":clip,"kind":"sword","dual":true,"two":false,"phase":phase,"p":p,"combo_index":combo,"combo_chained":combo>0,"combo_from_progress":0.18 if combo>0 else 0.0,"combo_from_index":combo-1,"attack_hand":"r" if combo%2==0 else "l","enabled":enabled,"stage":stage,"step":step,"time_s":clock_s,"poses":poses,"weapons":weapons,"debug":model.melee_pose.get_debug_state()})
func timed_section(phase:String,combo:int,max_p:float,targets:Array):
 var spec:Dictionary=Catalog.DATA["sword"]
 var duration:float=spec["active" if phase=="attack" else phase]
 var frames:=ceili(duration*max_p*60.0)
 var targets_by_frame:Dictionary={}
 for p in targets:targets_by_frame[roundi(float(p)*duration*60.0)]=true
 for i in frames+1:
  var p:=minf(float(i)/(duration*60.0),max_p)
  if i==frames:p=max_p
  await advance_pose(phase,p,combo,true)
  if targets_by_frame.has(i) or i==frames:save_row(phase,p,combo,true,"chain",i)
func run():
 var out:="/tmp/dual_sword_snapshots.json"
 var clips:Array=["idle","walk","jog","sprint","crouch_idle","crouch_walk"]
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
  if arg.begins_with("--clips="):clips=Array(arg.trim_prefix("--clips=").split(","))
 initial_sources=source_hashes()
 var world:=Node3D.new();root.add_child(world)
 model=CharacterAnimator.new();world.add_child(model);model.set_process(false)
 model.anim_tree.active=false;model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.skeleton_updated.connect(func():snapshots+=1)
 pc=PlayerController.new();pc.process_mode=Node.PROCESS_MODE_DISABLED;pc.input_enabled=false;pc.collision_layer=0
 var shape:=CollisionShape3D.new();shape.name="CollisionShape3D";shape.shape=CylinderShape3D.new();pc.add_child(shape);world.add_child(pc)
 var floor_body:=StaticBody3D.new();floor_body.collision_layer=1
 var floor_shape:=CollisionShape3D.new();var floor_box:=BoxShape3D.new();floor_box.size=Vector3(20,0.1,20);floor_shape.shape=floor_box;floor_shape.position.y=-0.05;floor_body.add_child(floor_shape);world.add_child(floor_body)
 await physics_frame;await process_frame
 var armor:Array=[]
 for slot in ArmorCatalog.SLOTS:
  var parts:=ArmorVisual.slot_parts(slot)
  for bone in parts:
   var i:=model.skeleton.find_bone(bone);gather(parts[bone],model.skeleton.get_bone_global_rest(i).affine_inverse(),i,slot+":"+bone,armor);parts[bone].free()
 var skin:Array=[]
 for node in model.character.find_children("*","MeshInstance3D",true,false):
  if not node.skin:continue
  var bindings:Array=[]
  for i in node.skin.get_bind_count():
   var bone:int=node.skin.get_bind_bone(i)
   if bone<0:bone=model.skeleton.find_bone(node.skin.get_bind_name(i))
   bindings.append({"bone":bone,"pose":xf(node.skin.get_bind_pose(i))})
  for si in node.mesh.get_surface_count():
   var a:Array=node.mesh.surface_get_arrays(si)
   if a[Mesh.ARRAY_BONES]==null:continue
   var vertices:Array=[]
   for v in a[Mesh.ARRAY_VERTEX]:vertices.append(vec(v))
   skin.append({"name":str(node.name),"vertices":vertices,"indices":Array(a[Mesh.ARRAY_INDEX]),"bones":Array(a[Mesh.ARRAY_BONES]),"weights":Array(a[Mesh.ARRAY_WEIGHTS]),"bindings":bindings})
 var names:Array=[];var parents:Array=[]
 for i in model.skeleton.get_bone_count():names.append(model.skeleton.get_bone_name(i));parents.append(model.skeleton.get_bone_parent(i))
 model.melee_pose.set_combat_state("sword",false,false,"idle",0.0,true,true,0,false,0.0,true,"r",-1)
 var weapons:Dictionary={}
 for side in ["r","l"]:
  var weapon:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.get("off_weapon")
  assert(is_instance_valid(weapon))
  var parts:Array=[];var markers:Dictionary={}
  for child in weapon.get_children():
   if child is Node3D:gather(child,Transform3D.IDENTITY,-1,"weapon_"+side,parts)
  for name in ["GripRight","GripLeft","Base","Tip"]:markers[name]=vec((weapon.get_node(name) as Node3D).position)
  weapons[side]={"parts":parts,"markers":markers,"own_hand_grip_marker":"GripRight","instance_id":weapon.get_instance_id()}
 assert(weapons.r.instance_id!=weapons.l.instance_id,"Two distinct actual weapon nodes required")
 for gait in clips:
  clip=gait;clock_s=0.0
  for i in 36:await advance_pose("idle",0.0,0,false)
  for i in 31:
   await advance_pose("idle",0.0,0,false)
   if i in [0,15,30]:save_row("idle",0.0,0,false,"carry",i)
  for i in 37:
   await advance_pose("idle",0.0,0,true)
   if i in [0,6,12,24,36]:save_row("idle",0.0,0,true,"draw",i)
  for i in 19:
   await advance_pose("idle",0.0,0,true)
   if i in [0,18]:save_row("idle",0.0,0,true,"ready",i)
  for i in 37:
   await advance_pose("block",float(i)/36.0,0,true)
   if i in [0,6,12,24,36]:save_row("block",float(i)/36.0,0,true,"guard",i)
  for i in 25:
   await advance_pose("idle",0.0,0,true)
   if i in [0,24]:save_row("idle",0.0,0,true,"guard_release",i)
  for combo in 4:
   await timed_section("windup",combo,1.0,[0.0,0.5,1.0])
   await timed_section("attack",combo,1.0,[0.0,0.25,0.5,0.75,1.0])
   await timed_section("recovery",combo,0.18 if combo<3 else 1.0,[0.0,0.10,0.18] if combo<3 else [0.0,0.5,1.0])
  print("DUAL_EXPORT|",gait,"|total=",rows.size())
 var final_sources:=source_hashes()
 if initial_sources!=final_sources:push_error("Runtime source changed during export. Invalid result.");quit(2);return
 var data:={"fixture_version":"dual_swords_v1","method":"Actual 60 Hz runtime modifiers; skeleton_updated final matrices; exact actual two weapon meshes and markers, rigid bone-attached armor and LBS body.","runtime_timing":true,"bones":names,"bone_parents":parents,"armor":armor,"skin":skin,"weapons":weapons,"rows":rows,"source_sha256_at_start":initial_sources,"source_sha256_at_end":final_sources,"sources_unchanged_during_export":true,"skeleton_global_transform":xf(model.skeleton.global_transform),"controller_in_tree":true,"floor_fixture":true,"snapshot_count":snapshots}
 var file:=FileAccess.open(out,FileAccess.WRITE);assert(file!=null);file.store_string(JSON.stringify(data));file.close()
 print("DUAL_SWORD_EXPORT|",out,"|samples=",rows.size(),"|snapshots=",snapshots)
 quit()
