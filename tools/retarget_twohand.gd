extends SceneTree
## Reconstructed after the execution workspace reset. Self-contained equivalent
## of the verified twohand_fullbody baker; no dependency on runtime modifiers.
## Source: official KayKit Character Animations 1.1, CC0 CombatMelee GLB.
## godot --headless --path PROJECT -s res://tools/retarget_twohand.gd -- 
##   --source=/absolute/Rig_Medium_CombatMelee.glb 
##   --output=res://assets/animations/twohand_fullbody.res
## Optional --target=res://assets/characters/ubc_male/ubc_male.scn
## --align-arms is accepted for compatibility; arm alignment is always enabled.
const HZ := 60.0
const CLIPS := ['Melee_2H_Attack_Chop','Melee_2H_Attack_Slice','Melee_2H_Idle']
const BONE_MAP := {
 'pelvis':'hips','spine_01':'spine','spine_03':'chest','Head':'head',
 'upperarm_l':'upperarm.l','lowerarm_l':'lowerarm.l','hand_l':'wrist.l',
 'upperarm_r':'upperarm.r','lowerarm_r':'lowerarm.r','hand_r':'wrist.r',
 'thigh_l':'upperleg.l','calf_l':'lowerleg.l','foot_l':'foot.l','ball_l':'toes.l',
 'thigh_r':'upperleg.r','calf_r':'lowerleg.r','foot_r':'foot.r','ball_r':'toes.r'}
var source:Skeleton3D
var target:Skeleton3D
var actual_player:AnimationPlayer
var source_order:Array[int]=[]
var target_order:Array[int]=[]
var source_rest:Array[Quaternion]=[]
var target_rest:Array[Quaternion]=[]
var source_global_rest:Array[Quaternion]=[]
var target_global_rest:Array[Quaternion]=[]
var mapped_indices:Dictionary={}
var child_alignment:Dictionary={}
var conversion:=Quaternion.IDENTITY
var poles:Dictionary={}
var grip_error_right:=0.0
var grip_error_left:=0.0
var max_foot_error:=0.0

func _initialize():run.call_deferred()
func run():
 var source_path:=''
 var output:=''
 var target_path:='res://assets/characters/ubc_male/ubc_male.scn'
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with('--source='):source_path=arg.trim_prefix('--source=')
  elif arg.begins_with('--output='):output=arg.trim_prefix('--output=')
  elif arg.begins_with('--target='):target_path=arg.trim_prefix('--target=')
  elif arg=='--align-arms':pass
  elif arg=='--check-script':quit();return
  else:push_error('Unknown argument: '+arg);quit(2);return
 if source_path.is_empty() or output.is_empty():
  push_error('Explicit --source and --output required; original resources are never overwritten implicitly.');quit(2);return
 if not FileAccess.file_exists(source_path) or not ResourceLoader.exists(target_path):
  push_error('Missing official source GLB or UBC target scene.');quit(2);return
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 assert(doc.append_from_file(source_path,state)==OK)
 var source_scene:=doc.generate_scene(state);root.add_child(source_scene)
 var target_scene:Node=(load(target_path) as PackedScene).instantiate();root.add_child(target_scene)
 source=source_scene.find_child('Skeleton3D',true,false) as Skeleton3D
 target=target_scene.find_child('Skeleton3D',true,false) as Skeleton3D
 actual_player=source_scene.find_child('AnimationPlayer',true,false) as AnimationPlayer
 assert(source!=null and target!=null and actual_player!=null)
 assert(source.get_bone_count()==23 and target.get_bone_count()==65)
 actual_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 source_order=ordered_bones(source);target_order=ordered_bones(target)
 source_rest=local_rests(source);target_rest=local_rests(target)
 source_global_rest=globals(source,source_order,source_rest)
 target_global_rest=globals(target,target_order,target_rest)
 conversion=(target.global_basis.orthonormalized().get_rotation_quaternion().inverse()*source.global_basis.orthonormalized().get_rotation_quaternion()).normalized()
 for target_name in BONE_MAP:
  var tb:=target.find_bone(target_name);var sb:=source.find_bone(BONE_MAP[target_name])
  assert(tb>=0 and sb>=0);mapped_indices[tb]=sb
 setup_child_alignment()
 var library:=AnimationLibrary.new()
 library.resource_name='KayKit CC0 full-body two-hand UBC adaptation'
 library.set_meta('source_url','https://kaylousberg.itch.io/kaykit-character-animations')
 library.set_meta('source_license','CC0 1.0 Universal; official KayKit 1.1 License.txt')
 library.set_meta('source_sha256',FileAccess.get_sha256(source_path))
 library.set_meta('retarget_method','Actual AnimationPlayer full TRS; source global-rest orientation; proportion-normalized pelvis and ankle trajectories; analytic limb IK; rigid 13 cm grips; calibrated cutting edge; 60 Hz')
 library.set_meta('weapon_axes','+Y shaft to blade, +X cutting edge, +/-Z broad face; hand knuckles +X, hand back +/-Z')
 library.set_meta('source_limitation','Original KayKit cartoon has wide grips and short legs; source continuous trajectory adapted for UBC. Axe is raised diagonal chop, not straight sagittal overhead.')
 library.set_meta('recovery_status','Reconstructed source after executor reset; rerun saved-resource and visual QA before treating the reconstructed bake as verified.')
 for name in CLIPS:
  assert(actual_player.has_animation(name))
  var a:=retarget(actual_player.get_animation(name),name)
  assert(validate_clip(a));assert(library.add_animation(name,a)==OK)
 assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output).get_base_dir())==OK)
 assert(ResourceSaver.save(library,output,ResourceSaver.FLAG_COMPRESS)==OK)
 var reloaded:=ResourceLoader.load(output,'AnimationLibrary',ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
 assert(reloaded!=null and reloaded.get_animation_list().size()==3)
 for name in CLIPS:assert(validate_clip(reloaded.get_animation(name)))
 print('TWOHAND_BAKE_PASS|output=',output,'|clips=3|hz=60')
 source_scene.free();target_scene.free();quit()

func ordered_bones(sk:Skeleton3D)->Array[int]:
 var result:Array[int]=[];var visited:Dictionary={}
 for b in sk.get_bone_count():append_parent_first(sk,b,visited,result)
 return result
func append_parent_first(sk:Skeleton3D,b:int,visited:Dictionary,result:Array[int]):
 if visited.has(b):return
 var parent:=sk.get_bone_parent(b)
 if parent>=0:append_parent_first(sk,parent,visited,result)
 visited[b]=true;result.append(b)
func local_rests(sk:Skeleton3D)->Array[Quaternion]:
 var result:Array[Quaternion]=[]
 for b in sk.get_bone_count():result.append(sk.get_bone_rest(b).basis.orthonormalized().get_rotation_quaternion().normalized())
 return result
func globals(sk:Skeleton3D,order:Array[int],local:Array[Quaternion])->Array[Quaternion]:
 var result:Array[Quaternion]=[];result.resize(sk.get_bone_count())
 for b in order:
  var parent:=sk.get_bone_parent(b)
  result[b]=((result[parent]*local[b]) if parent>=0 else local[b]).normalized()
 return result
func setup_child_alignment():
 var children:={
  'upperarm_l':['lowerarm_l','lowerarm.l'],'upperarm_r':['lowerarm_r','lowerarm.r'],
  'lowerarm_l':['hand_l','wrist.l'],'lowerarm_r':['hand_r','wrist.r'],
  'hand_l':['middle_01_l','hand.l'],'hand_r':['middle_01_r','hand.r']}
 for name in children:
  var b:=target.find_bone(name)
  var target_child:=target.find_bone(children[name][0]);var source_child:=source.find_bone(children[name][1])
  child_alignment[b]=Quaternion(target.get_bone_rest(target_child).origin.normalized(),source.get_bone_rest(source_child).origin.normalized()).normalized()
func target_locals(source_global:Array[Quaternion])->Array[Quaternion]:
 var result:Array[Quaternion]=[];var target_global:Array[Quaternion]=[]
 result.resize(target.get_bone_count());target_global.resize(target.get_bone_count())
 for b in target_order:
  var parent:=target.get_bone_parent(b)
  var parent_rotation:Quaternion=target_global[parent] if parent>=0 else Quaternion.IDENTITY
  var local:Quaternion=target_rest[b]
  if mapped_indices.has(b):
   var sb:int=mapped_indices[b]
   var delta:Quaternion=source_global[sb]*source_global_rest[sb].inverse()
   var desired:Quaternion=(conversion*delta*conversion.inverse()*target_global_rest[b]).normalized()
   if child_alignment.has(b):desired=(conversion*source_global[sb]*(child_alignment[b] as Quaternion)).normalized()
   local=(parent_rotation.inverse()*desired).normalized()
  result[b]=local;target_global[b]=(parent_rotation*local).normalized()
 return result
func frame_count(length:float)->int:return int(ceil(length*HZ-0.0001))

func retarget(original:Animation,clip_name:String)->Animation:
 var animation:=Animation.new();animation.resource_name=clip_name
 animation.length=original.length;animation.step=1.0/HZ
 animation.loop_mode=Animation.LOOP_LINEAR if clip_name=='Melee_2H_Idle' else Animation.LOOP_NONE
 animation.set_meta('source_clip',clip_name)
 var rotation_tracks:Dictionary={};var source_tracks:Dictionary={}
 for tr in original.get_track_count():
  if original.track_get_type(tr)==Animation.TYPE_ROTATION_3D:
   var path:=original.track_get_path(tr)
   assert(path.get_subname_count()==1)
   var sb:=source.find_bone(path.get_subname(0));assert(sb>=0);source_tracks[sb]=tr
 for b in target_order:
  if target.get_bone_name(b)=='root':continue
  var tr:=animation.add_track(Animation.TYPE_ROTATION_3D)
  animation.track_set_path(tr,NodePath('Armature/Skeleton3D:'+target.get_bone_name(b)))
  animation.track_set_interpolation_type(tr,Animation.INTERPOLATION_LINEAR)
  animation.track_set_interpolation_loop_wrap(tr,clip_name=='Melee_2H_Idle')
  rotation_tracks[b]=tr
 var pelvis:=target.find_bone('pelvis');var hips:=source.find_bone('hips')
 var foot_scale:float=(target.get_bone_rest(target.find_bone('calf_l')).origin.length()+target.get_bone_rest(target.find_bone('foot_l')).origin.length())/(source.get_bone_rest(source.find_bone('lowerleg.l')).origin.length()+source.get_bone_rest(source.find_bone('foot.l')).origin.length())
 var ptr:=animation.add_track(Animation.TYPE_POSITION_3D)
 animation.track_set_path(ptr,NodePath('Armature/Skeleton3D:pelvis'))
 var poses:Array[Transform3D]=[];var errors:=0.0
 var count:=frame_count(original.length)
 actual_player.play(clip_name);actual_player.seek(0.0,true)
 var source_start_mid:Vector3=(source.get_bone_global_pose(source.find_bone('handslot.l')).origin+source.get_bone_global_pose(source.find_bone('handslot.r')).origin)*0.5-source.get_bone_global_pose(source.find_bone('chest')).origin
 for frame in count+1:
  var time:float=original.length if frame==count else frame/HZ
  actual_player.seek(time,true);source.force_update_all_bone_transforms()
  target.reset_bone_poses()
  # Preserve the original rotation-only base mapping, while sampling actual
  # source position/scale channels for the kinematic targets below.
  var local_source:Array[Quaternion]=source_rest.duplicate()
  for sb in source_tracks:local_source[sb]=original.rotation_track_interpolate(source_tracks[sb],time).normalized()
  var local_target:=target_locals(globals(source,source_order,local_source))
  for b in rotation_tracks:target.set_bone_pose_rotation(b,local_target[b])
  var sd:=source.get_bone_global_pose(hips).origin-source.get_bone_global_rest(hips).origin
  var shift:=Vector3(sd.x*1.2,sd.y*foot_scale,sd.z*1.2)
  var pelvis_parent_basis:=target.get_bone_global_pose(target.get_bone_parent(pelvis)).basis
  # UBC root is rotated -90 degrees about X: a skeleton-space Y displacement
  # MUST be converted to pelvis-parent space instead of written as local Y.
  target.set_bone_pose_position(pelvis,target.get_bone_rest(pelvis).origin+pelvis_parent_basis.inverse()*(conversion*shift))
  var lower_by:=0.0
  for side in ['l','r']:
   var sf:=source.find_bone('foot.'+side);var tf:=target.find_bone('foot_'+side)
   var diff:=source.get_bone_global_pose(sf).origin-source.get_bone_global_rest(sf).origin
   var goal:=target.get_bone_global_rest(tf).origin+conversion*Vector3(diff.x,diff.y*foot_scale,diff.z*1.2)
   var hip:=target.get_bone_global_pose(target.find_bone('thigh_'+side)).origin
   var reach:=target.get_bone_rest(target.find_bone('calf_'+side)).origin.length()+target.get_bone_rest(tf).origin.length()-0.006
   var horizontal:=Vector2(hip.x-goal.x,hip.z-goal.z).length_squared()
   var permitted:=sqrt(maxf(reach*reach-horizontal,0.01))
   lower_by=maxf(lower_by,hip.y-goal.y-permitted)
  target.set_bone_pose_position(pelvis,target.get_bone_pose_position(pelvis)-pelvis_parent_basis.inverse()*Vector3.UP*lower_by)
  for side in ['l','r']:
   var sf:=source.find_bone('foot.'+side);var tf:=target.find_bone('foot_'+side)
   var diff:=source.get_bone_global_pose(sf).origin-source.get_bone_global_rest(sf).origin
   var goal:=target.get_bone_global_rest(tf).origin+conversion*Vector3(diff.x,diff.y*foot_scale,diff.z*1.2)
   var fb:=target.get_bone_global_pose(tf).basis
   var knee:=target.get_bone_global_pose(target.find_bone('calf_'+side)).origin
   solve_leg(target.find_bone('thigh_'+side),target.find_bone('calf_'+side),tf,goal,knee)
   set_global_basis(tf,fb)
   max_foot_error=maxf(max_foot_error,target.get_bone_global_pose(tf).origin.distance_to(goal))
  var sc:=source.get_bone_global_pose(source.find_bone('chest')).origin
  var tc:=target.get_bone_global_pose(target.find_bone('spine_03')).origin
  var left:=source.get_bone_global_pose(source.find_bone('handslot.l'))
  var right:=source.get_bone_global_pose(source.find_bone('handslot.r'))
  var mid:Vector3=(left.origin+right.origin)*0.5
  var relative:=mid-sc
  var lift:float=(relative.y-source_start_mid.y)*(3.0 if 'Chop' in clip_name else 0.5)
  var center:=tc+conversion*(relative*0.90+Vector3.UP*lift)
  var wb:Basis=Basis(conversion)*right.basis.orthonormalized()
  var pose:=Transform3D(wb,center+wb.y*0.065)
  for side in ['l','r']:
   var elbow:=source.get_bone_global_pose(source.find_bone('lowerarm.'+side)).origin
   poles[side]=tc+conversion*(elbow-sc)*0.90
  # Compact the source's approximately 0.57 m handslot span into one rigid
  # 13 cm pair, then project that pair into BOTH arms' feasible reach.
  for iteration in 5:
   for side in ['r','l']:
    var point:Vector3=pose.origin+pose.basis.y*(0.0 if side=='r' else -0.13)
    var shoulder:=target.get_bone_global_pose(target.find_bone('upperarm_'+side)).origin
    var reach:float=target.get_bone_rest(target.find_bone('lowerarm_'+side)).origin.length()+target.get_bone_rest(target.find_bone('hand_'+side)).origin.length()-0.10
    var delta:=point-shoulder
    if delta.length()>reach:pose.origin-=delta.normalized()*(delta.length()-reach)
  for side in ['r','l']:grip(side,pose.origin+pose.basis.y*(0.0 if side=='r' else -0.13),pose.basis)
  errors=maxf(errors,maxf(grip_error_right,grip_error_left));poses.append(pose)
  for b in rotation_tracks:animation.rotation_track_insert_key(rotation_tracks[b],time,target.get_bone_pose_rotation(b))
  animation.position_track_insert_key(ptr,time,target.get_bone_pose_position(pelvis))
 # Measure the captured stroke, not an arbitrary assumed weapon roll.
 var peak:=1;var best_speed:=0.0
 for f in range(1,poses.size()-1):
  var velocity:Vector3=(poses[f+1]*Vector3(0,0.85,0)-poses[f-1]*Vector3(0,0.85,0))*30.0
  var transverse:=velocity.slide(poses[f].basis.y)
  if transverse.length()>best_speed:best_speed=transverse.length();peak=f
 var cutting:Vector3=(poses[peak+1]*Vector3(0,0.85,0)-poses[peak-1]*Vector3(0,0.85,0)).slide(poses[peak].basis.y).normalized()
 # Measured optimal rolls were -0.274 Chop and -0.223 Slice. A shared -0.25
 # aligns both and avoids a large idle-to-strike palm roll discontinuity.
 var roll:=-0.25
 for frame in count+1:
  var time:float=original.length if frame==count else frame/HZ
  actual_player.seek(time,true)
  for b in rotation_tracks:target.set_bone_pose_rotation(b,animation.rotation_track_interpolate(rotation_tracks[b],time))
  target.set_bone_pose_position(pelvis,animation.position_track_interpolate(ptr,time))
  poses[frame].basis=poses[frame].basis*Basis(Vector3.UP,roll)
  var sc:=source.get_bone_global_pose(source.find_bone('chest')).origin
  var tc:=target.get_bone_global_pose(target.find_bone('spine_03')).origin
  for side in ['r','l']:
   var elbow:=source.get_bone_global_pose(source.find_bone('lowerarm.'+side)).origin
   poles[side]=tc+conversion*(elbow-sc)*0.90
   grip(side,poses[frame].origin+poses[frame].basis.y*(0.0 if side=='r' else -0.13),poses[frame].basis)
  errors=maxf(errors,maxf(grip_error_right,grip_error_left))
  for b in rotation_tracks:animation.track_set_key_value(rotation_tracks[b],frame,target.get_bone_pose_rotation(b))
 animation.set_meta('weapon_poses_60hz',poses)
 animation.set_meta('source_full_trs',true)
 animation.set_meta('grip_spacing_m',0.13)
 animation.set_meta('max_grip_error_m',errors)
 animation.set_meta('edge_peak_time',peak/HZ)
 animation.set_meta('edge_peak_speed_mps',best_speed)
 animation.set_meta('edge_roll_radians',roll)
 animation.set_meta('edge_peak_alignment',poses[peak].basis.x.dot(cutting))
 animation.set_meta('retarget_note','Source full-body rotations plus scaled pelvis and ankle trajectories; compact 13 cm grip adaptation. Source cartoon proportions require limb-specific normalization.')
 print('FULLBODY|',clip_name,'|length=',original.length,'|leg_scale=',foot_scale,'|grip_error=',errors,'|foot_error=',max_foot_error,'|edge_peak=',peak/HZ,'|edge_dot=',poses[peak].basis.x.dot(cutting))
 return animation

func set_global_basis(bone:int,basis:Basis):
 var parent:=target.get_bone_parent(bone)
 var parent_basis:=target.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 target.set_bone_pose_rotation(bone,(parent_basis.inverse()*basis).orthonormalized().get_rotation_quaternion())
func rotate_global(bone:int,q:Quaternion):
 if bone>=0:set_global_basis(bone,Basis(q)*target.get_bone_global_pose(bone).basis)
func solve_leg(a:int,b:int,c:int,goal:Vector3,pole:Vector3):
 var origin:=target.get_bone_global_pose(a).origin;var joint:=target.get_bone_global_pose(b).origin;var endpoint:=target.get_bone_global_pose(c).origin
 var l1:=origin.distance_to(joint);var l2:=joint.distance_to(endpoint);var delta:=goal-origin
 var distance:=clampf(delta.length(),absf(l1-l2)+0.001,l1+l2-0.001)
 var direction:=delta.normalized();var bend:=(pole-origin).slide(direction).normalized()
 if bend.length_squared()<0.1:bend=Vector3.FORWARD.slide(direction).normalized()
 var adjacent:float=(l1*l1-l2*l2+distance*distance)/(2*distance)
 var desired:=origin+direction*adjacent+bend*sqrt(maxf(l1*l1-adjacent*adjacent,0))
 rotate_global(a,Quaternion((joint-origin).normalized(),(desired-origin).normalized()))
 joint=target.get_bone_global_pose(b).origin;endpoint=target.get_bone_global_pose(c).origin
 rotate_global(b,Quaternion((endpoint-joint).normalized(),(origin+direction*distance-joint).normalized()))
func solve_arm(side:String,point:Vector3,pole:Vector3):
 var upper:=target.find_bone('upperarm_'+side);var lower:=target.find_bone('lowerarm_'+side);var hand:=target.find_bone('hand_'+side)
 var origin:=target.get_bone_global_pose(upper).origin
 var elbow:=target.get_bone_global_pose(lower).origin;var wrist:=target.get_bone_global_pose(hand).origin
 var a:=origin.distance_to(elbow);var b:=elbow.distance_to(wrist);var delta:=point-origin
 var length:=clampf(delta.length(),absf(a-b)+0.005,a+b-0.004)
 var forward:=delta.normalized();var bend:=(pole-origin).slide(forward).normalized()
 if bend.length_squared()<0.1:bend=Vector3.DOWN.slide(forward).normalized()
 var adjacent:=(a*a-b*b+length*length)/(2.0*length)
 var height:=sqrt(maxf(a*a-adjacent*adjacent,0.0))
 var desired_elbow:=origin+forward*adjacent+bend*height
 rotate_global(upper,Quaternion((elbow-origin).normalized(),(desired_elbow-origin).normalized()))
 elbow=target.get_bone_global_pose(lower).origin;wrist=target.get_bone_global_pose(hand).origin
 rotate_global(lower,Quaternion((wrist-elbow).normalized(),(origin+forward*length-elbow).normalized()))
func grip(side:String,point:Vector3,wb:Basis):
 var hand:=target.find_bone('hand_'+side)
 var a:=target.get_bone_rest(target.find_bone('index_01_'+side)).origin
 var b:=target.get_bone_rest(target.find_bone('pinky_01_'+side)).origin
 var across:=(a-b).normalized();var along:=((a+b)*0.5).slide(across).normalized()
 var outward:=along.cross(across).normalized()
 var sign_side:=-1.0 if side=='l' else 1.0
 outward*=sign_side;across*=sign_side
 var palm:=Basis(outward,along,across)
 var back:=wb.z*sign_side
 var desired:=Basis(back,wb.x,back.cross(wb.x))
 var hb:=(desired*palm.inverse()).orthonormalized()
 var local_grip:=along*0.087-outward*0.025
 var wrist:=point-hb*local_grip
 solve_arm(side,wrist,poles[side]);set_global_basis(hand,hb);curl_fingers(side)
 var error:float=(target.get_bone_global_pose(hand)*local_grip).distance_to(point)
 if side=='r':grip_error_right=error
 else:grip_error_left=error
func curl_fingers(side:String):
 for finger in ['index','middle','ring','pinky']:
  for joint in 3:
   var b:=target.find_bone(finger+'_%02d_'%(joint+1)+side)
   var angle:float=[1.02,1.30,0.92][joint]
   target.set_bone_pose_rotation(b,target.get_bone_rest(b).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle))
 for joint in 3:
  var b:=target.find_bone('thumb_%02d_'%(joint+1)+side)
  var angle:float=[0.36,0.64,0.64][joint]
  target.set_bone_pose_rotation(b,target.get_bone_rest(b).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle))
func validate_clip(a:Animation)->bool:
 if a==null or a.get_track_count()!=65:return false
 for tr in a.get_track_count():
  var typ:=a.track_get_type(tr)
  if typ==Animation.TYPE_POSITION_3D and String(a.track_get_path(tr).get_subname(0))!='pelvis':return false
  if typ not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D]:return false
  if a.track_get_key_count(tr)!=frame_count(a.length)+1:return false
  for k in a.track_get_key_count(tr):
   var value=a.track_get_key_value(tr,k)
   if not value.is_finite():return false
   if typ==Animation.TYPE_ROTATION_3D and absf(value.length_squared()-1.0)>.001:return false
 return true
