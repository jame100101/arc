class_name WeaponPickupMotion
extends SkeletonModifier3D
## Contact-timed pickup, not teleporting the controller or stretching bones.
## Runs last: grounded feet stay planted while pelvis/torso lower, the open
## hand reaches the actual world grip, closes, then the SAME rigid item lifts.
const LIFT_SECONDS := 0.90
const CANCEL_SECONDS := 0.22
var animator: Node
var mode := ""
var item: Dictionary = {}
var hold_progress := 0.0
var elapsed := 0.0
var contact_error := INF
var contact_ready := false
var ground_pose := Transform3D.IDENTITY
var last_weapon_pose := Transform3D.IDENTITY
var _cancel_from: Array[Transform3D] = []
var _last_bones: Array[Transform3D] = []
var _b := {}
var _initial_hands := {}
var _initial_gear := {}
var _cancel_gear := {}
var _gear_hand_rel := {}
var _reach_start := Transform3D.IDENTITY
var _reach_start_captured := false
var _initial_pelvis := Vector3.ZERO
var _body_weight := 0.0
var debug := {}
var _elbow_memory := {}
var _initial_chest := Transform3D.IDENTITY
var _arm_metrics := {}
var _contact_shoulder := Vector3.ZERO
var _contact_wrist := Vector3.ZERO
var _contact_basis := Basis.IDENTITY
var _roll_memory := {}
var _roll_applied := {}
var _stow_release := {}
var _lift_start_shoulder := Vector3.ZERO
var _visual_vertices := {}
var _quick_stowed := false

func is_busy() -> bool: return mode != ""
func is_lifting() -> bool: return mode == "lift"
func _bone(n:String) -> int:
 if not _b.has(n): _b[n]=get_skeleton().find_bone(n)
 return _b[n]
func begin_preview(target:Dictionary,p:float) -> void:
 if mode=="lift" or mode=="cancel":return
 if mode=="" or item.get("id","")!=target.get("id",""):
  item=target;mode="reach";elapsed=0.0;contact_ready=false;contact_error=INF
  var visual:Node3D=target.body.get_child(0).get_child(0)
  ground_pose=visual.global_transform
  _initial_hands.clear();_initial_gear.clear();_gear_hand_rel.clear();_cancel_gear.clear();_reach_start_captured=false;_elbow_memory.clear();_roll_memory.clear();_roll_applied.clear();_stow_release.clear();_quick_stowed=false
 hold_progress=clampf(p,0.0,1.0)
func acquire() -> void:
 if mode!="reach":return
 mode="lift";elapsed=0.0;hold_progress=1.0
func cancel() -> void:
 if mode=="" or mode=="cancel" or mode=="lift":return
 mode="cancel";elapsed=0.0;_cancel_from=_last_bones.duplicate()
 contact_ready=false
 _cancel_gear.clear()
 var pose:Node=animator.melee_pose
 for pair in [[pose.weapon,"r"],[pose.shield_visual,"l"]]:
  if is_instance_valid(pair[0]):_cancel_gear[pair[1]]=pair[0].transform
func reset() -> void:
 mode="";item={};hold_progress=0.0;elapsed=0.0;contact_ready=false
 _initial_hands.clear();_initial_gear.clear();_gear_hand_rel.clear();_cancel_gear.clear();_cancel_from.clear();_last_bones.clear();_elbow_memory.clear();_roll_memory.clear();_roll_applied.clear();_stow_release.clear();_quick_stowed=false
func _set_basis(sk:Skeleton3D,b:int,basis:Basis) -> void:
 var p:=sk.get_bone_parent(b)
 var pb:=sk.get_bone_global_pose(p).basis if p>=0 else Basis.IDENTITY
 sk.set_bone_pose_rotation(b,(pb.inverse()*basis).orthonormalized().get_rotation_quaternion())
func _rot(sk:Skeleton3D,b:int,axis:Vector3,a:float) -> void:
 _set_basis(sk,b,Basis(axis,a)*sk.get_bone_global_pose(b).basis)
func _frame_y(direction:Vector3,normal:Vector3) -> Basis:
 var y:=direction.normalized()
 var x:=normal.slide(y).normalized()
 if x.length_squared()<0.1:x=Vector3.RIGHT.slide(y).normalized()
 return Basis(x,y,x.cross(y)).orthonormalized()

func _solve(sk:Skeleton3D,upper:int,lower:int,end:int,target:Vector3,pole:Vector3) -> void:
 var a:=sk.get_bone_global_pose(upper).origin
 var b:=sk.get_bone_global_pose(lower).origin
 var c:=sk.get_bone_global_pose(end).origin
 var l1:=a.distance_to(b);var l2:=b.distance_to(c)
 var delta:=target-a;var d:=clampf(delta.length(),absf(l1-l2)+0.001,l1+l2-0.002)
 var axis:=delta.normalized();var bend:=(pole-a).slide(axis).normalized()
 if bend.length_squared()<0.1:bend=Vector3.FORWARD.slide(axis).normalized()
 var adjacent:=(l1*l1-l2*l2+d*d)/(2.0*d)
 var knee:=a+axis*adjacent+bend*sqrt(maxf(0.0,l1*l1-adjacent*adjacent))
 _set_basis(sk,upper,Basis(Quaternion((b-a).normalized(),(knee-a).normalized()))*sk.get_bone_global_pose(upper).basis)
 b=sk.get_bone_global_pose(lower).origin;c=sk.get_bone_global_pose(end).origin
 _set_basis(sk,lower,Basis(Quaternion((c-b).normalized(),(a+axis*d-b).normalized()))*sk.get_bone_global_pose(lower).basis)
func _arm(sk:Skeleton3D,side:String,target:Vector3,desired_hand:Basis,orient_hand:bool=true,wrist_limit:float=PI) -> void:
 var upper:=_bone("upperarm_"+side);var lower:=_bone("lowerarm_"+side);var hand:=_bone("hand_"+side)
 var root:=sk.get_bone_global_pose(upper).origin
 var l1:=sk.get_bone_rest(lower).origin.length();var l2:=sk.get_bone_rest(hand).origin.length()
 var delta:=target-root;var distance:=clampf(delta.length(),maxf(0.18,absf(l1-l2)+0.008),l1+l2-0.008)
 var aim:=delta.normalized()
 var wrist:=root+aim*distance
 var adjacent:=(l1*l1-l2*l2+distance*distance)/(2.0*distance)
 var height:=sqrt(maxf(0.000001,l1*l1-adjacent*adjacent))
 var sign_side:=1.0 if side=="l" else -1.0
 var chest:=sk.get_bone_global_pose(_bone("spine_03"))
 var chest_basis:Basis=(chest.basis*sk.get_bone_global_rest(_bone("spine_03")).basis.inverse()).orthonormalized()
 var ideal:=root+Vector3(sign_side*0.12,-0.22,0.04)
 var upper_parent:=sk.get_bone_global_pose(sk.get_bone_parent(upper)).basis
 var upper_reference:Basis=(upper_parent*sk.get_bone_rest(upper).basis).orthonormalized()
 var neutral_lower:=desired_hand*sk.get_bone_rest(hand).basis.inverse()
 var neutral_axis:Vector3=(neutral_lower*Vector3.UP).normalized()
 if orient_hand:ideal=wrist-neutral_axis*l2
 var preferred:Vector3=(ideal-root).slide(aim).normalized()
 if preferred.length_squared()<0.1:preferred=(chest_basis*Vector3(sign_side,-0.3,0)).slide(aim).normalized()
 var actual_bend:Vector3=(sk.get_bone_global_pose(lower).origin-root).slide(aim).normalized()
 if actual_bend.length_squared()<0.1:actual_bend=preferred
 var old:Vector3=_elbow_memory.get(side,actual_bend)
 var best:=preferred;var best_cost:=INF
 var chest_inv:Transform3D=chest*sk.get_bone_global_rest(_bone("spine_03")).affine_inverse()
 chest_inv=chest_inv.affine_inverse()
 for i in range(-24,25):
  var bend:=preferred.rotated(aim,float(i)*PI/24.0)
  var elbow:=root+aim*adjacent+bend*height
  var forearm:Vector3=(wrist-elbow).normalized()
  var cost:=0.002*bend.distance_squared_to(preferred)+0.008*bend.distance_squared_to(old)
  if side=="l":
   var trial_upper:Vector3=(elbow-root).normalized()
   var neutral_upper:Basis=Basis(Quaternion(upper_reference.y,trial_upper))*upper_reference
   var hinge_x:=trial_upper.cross(forearm).normalized()
   var humerus_roll:=atan2(trial_upper.dot(neutral_upper.x.cross(hinge_x)),neutral_upper.x.dot(hinge_x))
   cost+=0.06*humerus_roll*humerus_roll+0.8*pow(maxf(0.0,absf(humerus_roll)-deg_to_rad(75)),2)
  if side=="l" and not orient_hand and _gear_hand_rel.has("l"):
   # Retained shield: keep the elbow below the shoulder instead of selecting
   # a rest-roll optimum that props the upper arm up like a wing. The hand
   # still drives the shield and its real mesh clearance is solved below.
   cost+=2.0*pow(maxf(0.0,elbow.y-root.y+0.025),2)
  if orient_hand:
   cost+=0.30*pow(maxf(0.0,0.94-forearm.dot(neutral_axis)),2)
   var trial_x:Vector3=(elbow-root).normalized().cross(forearm).normalized()
   var wanted_x:Vector3=neutral_lower.x.slide(forearm).normalized()
   var trial_roll:=atan2(forearm.dot(trial_x.cross(wanted_x)),trial_x.dot(wanted_x))
   cost+=0.035*pow(maxf(0.0,absf(trial_roll)-deg_to_rad(65)),2)
  var local_elbow:Vector3=chest_inv*elbow
  # Elbows may open sideways, but cannot go behind the upper back or cross
  # the ribcage just to hit a hand marker. The skin, not gear, owns this lane.
  var outward_limit:=maxf(0.17,sign_side*(chest_inv*root).x-0.015) if side=="l" else 0.17
  cost+=8.0*pow(maxf(0.0,outward_limit-sign_side*local_elbow.x),2)
  cost+=2.0*pow(maxf(0.0,-0.22-local_elbow.z),2)
  for t in [0.0,0.25,0.50,0.75,1.0]:
   var point:Vector3=elbow.lerp(wrist,t)
   cost+=3.0*MeleeArmClearance.point_correction(sk,point,0.065).length_squared()
   for leg in ["r","l"]:
    var knee:=sk.get_bone_global_pose(_bone("calf_"+leg)).origin
    cost+=5.0*pow(maxf(0.0,0.14-point.distance_to(knee)),2)
  if cost<best_cost:best_cost=cost;best=bend
 # Bound the elbow branch, while recomputing exact reach every frame.
 var old_projected:Vector3=old.slide(aim).normalized()
 if old_projected.length_squared()>0.5:
  var orbit:=atan2(aim.dot(old_projected.cross(best)),old_projected.dot(best))
  best=old_projected.rotated(aim,clampf(orbit,-8.0*get_process_delta_time(),8.0*get_process_delta_time()))
 _elbow_memory[side]=best
 var elbow:=root+aim*adjacent+best*height
 var upper_dir:Vector3=(elbow-root).normalized();var forearm:Vector3=(wrist-elbow).normalized()
 var normal:=upper_dir.cross(forearm).normalized()
 if normal.length_squared()<0.1:normal=(chest_basis*Vector3.UP*sign_side).slide(upper_dir).normalized()
 var upper_basis:=_frame_y(upper_dir,normal)
 var lower_basis:=_frame_y(forearm,normal)
 var twist:=0.0
 if orient_hand:
  var target_x:Vector3=neutral_lower.x.slide(forearm).normalized()
  twist=atan2(forearm.dot(lower_basis.x.cross(target_x)),lower_basis.x.dot(target_x))
  # Forearm pronation is explicit and continuous. The wrist never receives
  # an untracked 180-degree correction after an arbitrary two-bone swing.
  var previous_roll:float=_roll_memory.get(side,twist)
  twist=previous_roll+wrapf(twist-previous_roll,-PI,PI)
  _roll_memory[side]=twist
  var wanted_roll:=clampf(twist,-deg_to_rad(85),deg_to_rad(85))
  var applied:float=_roll_applied.get(side,wanted_roll)
  applied=move_toward(applied,wanted_roll,5.0*get_process_delta_time())
  _roll_applied[side]=applied
  lower_basis=Basis(forearm,applied)*lower_basis
 _set_basis(sk,upper,upper_basis)
 _set_basis(sk,lower,lower_basis)
 var neutral_hand:=lower_basis*sk.get_bone_rest(hand).basis
 var hb:=desired_hand if orient_hand else neutral_hand
 var hand_delta:=neutral_hand.get_rotation_quaternion().angle_to(hb.get_rotation_quaternion())
 if hand_delta>wrist_limit:hb=neutral_hand.slerp(hb,wrist_limit/hand_delta)
 _set_basis(sk,hand,hb)
 var wrist_delta:Basis=lower_basis.inverse()*hb*sk.get_bone_rest(hand).basis.inverse()
 _arm_metrics[side]={"wrist_deg":rad_to_deg(Quaternion.IDENTITY.angle_to(wrist_delta.get_rotation_quaternion())),"forearm_roll_deg":rad_to_deg(twist),"reach_error_m":target.distance_to(wrist),"elbow":elbow}

func _ground_hand(sk:Skeleton3D,side:String,pick:Transform3D) -> Basis:
 var a:=MeleeGripAnatomy.profile(sk,side)
 var shaft:=pick.basis.y.normalized()
 var up:=Vector3.UP.slide(shaft).normalized()
 if up.length_squared()<0.1:up=Vector3.BACK.slide(shaft).normalized()
 var dorsal:=shaft.cross(up)*(1.0 if side=="r" else -1.0)
 var distal:=(-up*0.86+shaft*0.51).normalized() if item.get("weapon","")=="spear" else -up
 return (Basis(dorsal,distal,dorsal.cross(distal))*a.source_frame.inverse()).orthonormalized()

func _visual_floor_gap(gear:Node3D,xf:Transform3D) -> float:
 var key:=gear.get_instance_id()
 if not _visual_vertices.has(key):
  var vertices:=PackedVector3Array()
  for child in gear.find_children("*","MeshInstance3D",true,false):
   var mesh:=child as MeshInstance3D
   var local:=gear.global_transform.affine_inverse()*mesh.global_transform
   for surface in mesh.mesh.get_surface_count():
    var arrays:=mesh.mesh.surface_get_arrays(surface)
    for vertex in arrays[Mesh.ARRAY_VERTEX]:vertices.append(local*vertex)
  _visual_vertices[key]=vertices
 var low:=INF
 for vertex in _visual_vertices[key]:low=minf(low,(xf*(gear.transform*(vertex as Vector3))).y)
 return low-float(item.body.global_position.y)

func _process_modification() -> void:
 if mode=="" or not is_instance_valid(animator):return
 var sk:=get_skeleton()
 if not sk:return
 elapsed+=get_process_delta_time()
 if mode=="cancel":
  var w:=1.0-smoothstep(0.0,CANCEL_SECONDS,elapsed)
  for i in mini(_cancel_from.size(),sk.get_bone_count()):sk.set_bone_pose(i,sk.get_bone_pose(i).interpolate_with(_cancel_from[i],w))
  var p:Node=animator.melee_pose
  for pair in [[p.weapon,"r"],[p.shield_visual,"l"]]:
   if is_instance_valid(pair[0]) and _cancel_gear.has(pair[1]):
    if pair[1]=="l" and item.get("weapon","")!="shield" and _gear_hand_rel.has("l"):
     pair[0].transform=sk.get_bone_global_pose(_bone("hand_l"))*(_gear_hand_rel.l as Transform3D)
    elif pair[1]=="r" and _quick_stowed:
     # Explicit quick-stow gameplay: return the empty hand first, then
     # reveal the original item in that hand, never floating from a back mount.
     pair[0].visible=w<=0.00001
     if _gear_hand_rel.has("r"):pair[0].transform=sk.get_bone_global_pose(_bone("hand_r"))*(_gear_hand_rel.r as Transform3D)
    else:
     pair[0].transform=pair[0].transform.interpolate_with(_cancel_gear[pair[1]],w)
  if elapsed>=CANCEL_SECONDS:reset()
  return
 var xf:Transform3D=animator.render_xf(sk)
 var inv:=xf.affine_inverse()
 var pose:Node=animator.melee_pose
 var incoming:Array[Transform3D]=[]
 for i in sk.get_bone_count():incoming.append(sk.get_bone_pose(i))
 var side:="l" if item.weapon=="shield" else "r"
 var combat_hand:=sk.get_bone_global_pose(_bone("hand_"+side))
 if _initial_hands.is_empty():
  for s in ["r","l"]:_initial_hands[s]=sk.get_bone_global_pose(_bone("hand_"+s))
  for pair in [[pose.weapon,"r"],[pose.shield_visual,"l"]]:
   if is_instance_valid(pair[0]) and pair[0].visible:_gear_hand_rel[pair[1]]=_initial_hands[pair[1]].affine_inverse()*pair[0].transform
  _initial_pelvis=sk.get_bone_pose_position(_bone("pelvis"))
  _initial_chest=sk.get_bone_global_pose(_bone("spine_03"))
 var lift:=clampf(elapsed/LIFT_SECONDS,0.0,1.0) if mode=="lift" else 0.0
 _body_weight=smoothstep(0.10,0.78,hold_progress)*(1.0-smoothstep(0.12,0.92,lift))
 var feet:={}
 for s in ["r","l"]:feet[s]=sk.get_bone_global_pose(_bone("foot_"+s))
 var local_grip:Vector3=inv*ground_pose.origin
 var pelvis:=_bone("pelvis")
 # A low asymmetric squat with hip hinge, rather than arms reaching from
 # standing height. No root movement and no hidden locomotion disable.
 var shift:=Vector3(clampf(local_grip.x*0.80+(0.085 if side=="r" else -0.085),-0.28,0.28),-0.54,clampf(0.15+(local_grip.z-0.65)*0.80,-0.13,0.28))*_body_weight
 sk.set_bone_pose_position(pelvis,sk.get_bone_pose_position(pelvis)+sk.get_bone_global_pose(sk.get_bone_parent(pelvis)).basis.inverse()*shift)
 _rot(sk,pelvis,Vector3.RIGHT,deg_to_rad(55.0)*_body_weight)
 _rot(sk,_bone("spine_01"),Vector3.RIGHT,deg_to_rad(8.0)*_body_weight)
 _rot(sk,_bone("spine_02"),Vector3.RIGHT,deg_to_rad(5.0)*_body_weight)
 _rot(sk,_bone("spine_03"),Vector3.RIGHT,deg_to_rad(2.0)*_body_weight)
 _rot(sk,_bone("neck_01"),Vector3.RIGHT,deg_to_rad(-15.0)*_body_weight)
 # Release the small combat shrug while the sword hand reaches down.
 # This only changes the local clavicle rotation, never its length/position;
 # the actual shoulder below is then used for the same contact solve.
 if item.weapon=="sword":
  var clavicle:=_bone("clavicle_r")
  sk.set_bone_pose_rotation(clavicle,sk.get_bone_pose_rotation(clavicle).slerp(sk.get_bone_rest(clavicle).basis.get_rotation_quaternion(),0.55*_body_weight))
 var ground_local:Transform3D=inv*ground_pose
 var ground_hand:=_ground_hand(sk,side,ground_local)
 var ground_wrist:=ground_local.origin-ground_hand*(MeleeGripAnatomy.profile(sk,side).legacy_grip_local as Vector3)
 var shoulder_to_grip:=sk.get_bone_global_pose(_bone("upperarm_"+side)).origin-ground_wrist
 var vertical:=sqrt(maxf(0.01,0.455*0.455-Vector2(shoulder_to_grip.x,shoulder_to_grip.z).length_squared()))
 var height_adjust:=clampf(vertical-shoulder_to_grip.y,-0.06,0.20)*pow(_body_weight,3)
 sk.set_bone_pose_position(pelvis,sk.get_bone_pose_position(pelvis)+sk.get_bone_global_pose(sk.get_bone_parent(pelvis)).basis.inverse()*Vector3.UP*height_adjust)
 for s in ["r","l"]:
  var foot:Transform3D=feet[s]
  if _body_weight>0.00001:
   var knee_now:=sk.get_bone_global_pose(_bone("calf_"+s)).origin
   var knee_pole:=knee_now.lerp(Vector3(-0.22 if s=="r" else 0.22,0.45,0.85),_body_weight)
   _solve(sk,_bone("thigh_"+s),_bone("calf_"+s),_bone("foot_"+s),foot.origin,knee_pole)
   _set_basis(sk,_bone("foot_"+s),foot.basis)
 var pick:Transform3D=inv*ground_pose
 var target_weapon:Node3D=pose.shield_visual if side=="l" else pose.weapon
 var incoming_weapon_basis:Basis=target_weapon.transform.basis if is_instance_valid(target_weapon) else pick.basis
 if mode=="lift" and is_instance_valid(target_weapon):
  var target:Transform3D=target_weapon.transform
  var travel:=smoothstep(0.26,0.96,lift)
  pick=pick.interpolate_with(target,travel)
  # Lift above the floor before turning the long shaft upright.
  pick.origin.y+=0.17*sin(travel*PI)
  target_weapon.transform=pick
 last_weapon_pose=xf*pick
 # Approach with a thumb-forward diagonal grasp, not a palm axis aimed
 # sideways while the elbow is behind the back. The shoulder descends first.
 var profile:=MeleeGripAnatomy.profile(sk,side)
 var hb:=ground_hand
 var grip_local:Vector3=profile.legacy_grip_local
 var held_relation:=ground_hand.inverse()*ground_local.basis
 if mode=="lift" and is_instance_valid(target_weapon):
  var turn:=smoothstep(0.48,0.97,lift)
  hb=_contact_basis.slerp(combat_hand.basis,turn)
  var grasp_relation:=ground_hand.inverse()*ground_local.basis
  var carry_relation:=combat_hand.basis.inverse()*incoming_weapon_basis
  held_relation=grasp_relation.slerp(carry_relation,smoothstep(0.54,0.94,lift))
  pick.basis=hb*held_relation
  if side=="r" and item.weapon=="spear":grip_local=grip_local.lerp(MeleeGripAnatomy.spear_grip_local(sk),turn)
 var wrist:=pick.origin-hb*grip_local
 if mode=="lift":
  var shoulder_now:=sk.get_bone_global_pose(_bone("upperarm_"+side)).origin
  if elapsed<=get_process_delta_time()+0.00001:_lift_start_shoulder=shoulder_now
  var carried:=_contact_wrist+(shoulder_now-_lift_start_shoulder)
  carried.y+=0.065*smoothstep(0.0,0.20,lift)
  carried.x=lerpf(carried.x,combat_hand.origin.x,smoothstep(0.02,0.40,lift))
  if side=="l":carried.z+=0.14*sin(smoothstep(0.0,0.70,lift)*PI)
  wrist=carried.lerp(combat_hand.origin,smoothstep(0.48,0.97,lift))
 var chest_motion:Transform3D=sk.get_bone_global_pose(_bone("spine_03"))*_initial_chest.affine_inverse()
 var initial:Transform3D=chest_motion*(_initial_hands[side] as Transform3D)
 var reach:=smoothstep(0.12,0.91,hold_progress)
 if mode=="reach":
  wrist=initial.origin.lerp(wrist,reach)+Vector3((-0.06 if side=="r" else 0.16)*sin(reach*PI),0.06*sin(reach*PI),(0.12 if side=="l" else 0.0)*sin(reach*PI))
  hb=initial.basis.slerp(hb,reach)
 _arm(sk,side,wrist,hb)
 if mode=="reach":
  _contact_shoulder=sk.get_bone_global_pose(_bone("upperarm_"+side)).origin
  _contact_wrist=sk.get_bone_global_pose(_bone("hand_"+side)).origin
  _contact_basis=sk.get_bone_global_pose(_bone("hand_"+side)).basis
 var close:=smoothstep(0.86,0.99,hold_progress)
 var regrip:=sin(smoothstep(0.54,0.94,lift)*PI) if mode=="lift" and item.weapon in ["sword","axe"] else 0.0
 if mode=="reach" and _gear_hand_rel.has(side):close=maxf(close,1.0-smoothstep(0.13,0.23,hold_progress))
 for finger in ["index","middle","ring","pinky","thumb"]:
  for joint in 3:
   var b:=_bone(finger+"_%02d_"%(joint+1)+side)
   var angle:float=([0.36,0.64,0.64] if finger=="thumb" else [1.02,1.30,0.92])[joint]*close
   sk.set_bone_pose_rotation(b,sk.get_bone_rest(b).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle))
 if close>0.5 and (mode=="lift" or hold_progress>0.75):
  var shaft:=pick.basis.y if mode=="lift" else ground_local.basis.y
  var grip:=sk.get_bone_global_pose(_bone("hand_"+side))*grip_local
  MeleeGripAnatomy.wrap_fingers(sk,side,grip,shaft,0.019 if item.weapon=="spear" else 0.018)
  pose._oppose_gripping_thumb(sk,side)
  for finger in ["index","middle","ring","pinky","thumb"]:
   var strength:float=close*(1.0-regrip*(0.18 if finger in ["thumb","index"] else 0.50))
   for joint in 3:
    var b:=_bone(finger+"_%02d_"%(joint+1)+side)
    sk.set_bone_pose_rotation(b,sk.get_bone_rest(b).basis.get_rotation_quaternion().slerp(sk.get_bone_pose_rotation(b),strength))
 # The other arm stays beside the ribs/thigh. Its elbow and wrist share
 # the same anatomical solve; no fixed world wrist is pasted onto a new arm.
 var free:="l" if side=="r" else "r"
 var hand0:Transform3D=_initial_hands[free]
 var sign_free:=1.0 if free=="l" else -1.0
 var free_shoulder:=sk.get_bone_global_pose(_bone("upperarm_"+free)).origin
 var carrying:bool=_gear_hand_rel.has(free)
 var free_target:=free_shoulder+Vector3(sign_free*0.21,-0.33,0.10) if carrying else free_shoulder+Vector3(sign_free*0.10,-0.40,0.07)
 var relaxed_shield:=carrying and free=="l"
 if relaxed_shield:free_target=free_shoulder+Vector3(0.40,-0.20,0.12)
 var body_hand:Transform3D=chest_motion*hand0
 var fw:=smoothstep(0.08,0.70,hold_progress)*(1.0-smoothstep(0.20,0.96,lift))
 var free_wrist:=body_hand.origin.lerp(free_target,fw)
 var free_basis:=hand0.basis if carrying else body_hand.basis
 _arm(sk,free,free_wrist,free_basis,carrying and not relaxed_shield,deg_to_rad(32.0))
 var free_gear:Node3D=pose.shield_visual if free=="l" else pose.weapon
 if carrying and is_instance_valid(free_gear) and free_gear.visible:
  free_gear.transform=sk.get_bone_global_pose(_bone("hand_"+free))*_gear_hand_rel[free]
  if relaxed_shield:
   for adjustment in 3:
    var gap:=_visual_floor_gap(free_gear,xf)
    if gap>=0.012:break
    free_wrist+=inv.basis*Vector3.UP*minf(0.012-gap,0.08)
    _arm(sk,free,free_wrist,free_basis,false)
    free_gear.transform=sk.get_bone_global_pose(_bone("hand_"+free))*_gear_hand_rel[free]
 # Return entire local arm chains, including the empty arm, to the same
 # incoming combat solution before disabling this modifier. The endpoint
 # cannot hide an elbow jump when only its wrist happened to match.
 var layer:=smoothstep(0.0,0.14,hold_progress)*(1.0-smoothstep(0.74,1.0,lift))
 for s in ["r","l"]:
  for part in ["clavicle_","upperarm_","lowerarm_","hand_"]:
   var bone:=_bone(part+s)
   sk.set_bone_pose(bone,incoming[bone].interpolate_with(sk.get_bone_pose(bone),layer))
  for finger in ["index","middle","ring","pinky","thumb"]:
   for joint in 3:
    var bone:=_bone(finger+"_%02d_"%(joint+1)+s)
    sk.set_bone_pose(bone,incoming[bone].interpolate_with(sk.get_bone_pose(bone),layer))
 if mode=="reach":_contact_basis=sk.get_bone_global_pose(_bone("hand_"+side)).basis
 if carrying and is_instance_valid(free_gear) and free_gear.visible:
  free_gear.transform=sk.get_bone_global_pose(_bone("hand_"+free))*_gear_hand_rel[free]
 if mode=="reach" and _gear_hand_rel.has(side) and is_instance_valid(target_weapon):
  if hold_progress<=0.18:
   target_weapon.transform=sk.get_bone_global_pose(_bone("hand_"+side))*(_gear_hand_rel[side] as Transform3D)
  else:
   # A clearly labelled quick inventory stow, not a claimed hand-to-back
   # animation. The old item stays owned; the new item still waits for contact.
   target_weapon.visible=false
   _quick_stowed=true
 if mode=="lift" and is_instance_valid(target_weapon):
  var actual_hand:=sk.get_bone_global_pose(_bone("hand_"+side))
  pick.origin=actual_hand*grip_local
  pick.basis=actual_hand.basis*held_relation
  target_weapon.transform=pick
  last_weapon_pose=xf*pick
 contact_error=(sk.get_bone_global_pose(_bone("hand_"+side))*grip_local).distance_to(pick.origin)
 contact_ready=mode=="reach" and hold_progress>=0.98 and contact_error<0.035
 _last_bones.clear()
 for i in sk.get_bone_count():_last_bones.append(sk.get_bone_pose(i))
 debug={"mode":mode,"hold":hold_progress,"lift":lift,"contact_error_m":contact_error,"contact_ready":contact_ready,"body_weight":_body_weight,"hand":side,"weapon":item.weapon,"shoulder":sk.get_bone_global_pose(_bone("upperarm_"+side)).origin,"wrist":sk.get_bone_global_pose(_bone("hand_"+side)).origin,"desired_wrist":wrist,"grip":pick.origin,"arms":_arm_metrics.duplicate(true)}
 if mode=="lift" and lift>=1.0:reset()
