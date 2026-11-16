class_name MeleeArmClearance
extends RefCounted
## Anatomical presentation constraints. Only the melee modifier invokes these;
## original slide/vault/roll/jump handoff returns before reaching this solver.
## Envelope follows the rotated chest, rather than using a world-axis capsule.
const CHEST_CENTER := Vector3(0.0, 1.355, -0.025)
const CHEST_RADII := Vector3(0.211, 0.183, 0.229)

static func _frame(sk: Skeleton3D) -> Transform3D:
 var b:=sk.find_bone("spine_03")
 return sk.get_bone_global_pose(b)*sk.get_bone_global_rest(b).affine_inverse()

static func point_correction(sk: Skeleton3D, point: Vector3, padding: float) -> Vector3:
 var frame:=_frame(sk)
 var p:=frame.affine_inverse()*point
 return frame.basis*_local_correction(p,padding)

static func _local_correction(p: Vector3, padding: float) -> Vector3:
 # Rounded box follows the actual flattened chest plate. An ellipsoid
 # underestimated its front corners and permitted a bracer to enter them.
 var lo:=Vector3(-0.185,1.185,-0.237)
 var hi:=Vector3(0.185,1.485,0.194)
 var closest:=p.clamp(lo,hi)
 var delta:=p-closest
 var distance:=delta.length()
 if distance>=padding:return Vector3.ZERO
 if distance>0.00001:return delta*(padding/distance-1.0)
 var front:=hi.z+padding-p.z
 var left:=p.x-lo.x+padding
 var right:=hi.x+padding-p.x
 var top:=hi.y+padding-p.y
 var bottom:=p.y-lo.y+padding
 var minimum:=minf(front,minf(left,minf(right,minf(top,bottom))))
 if minimum==left:return Vector3(-left,0,0)
 if minimum==right:return Vector3(right,0,0)
 if minimum==top:return Vector3(0,top,0)
 if minimum==bottom:return Vector3(0,-bottom,0)
 return Vector3(0,0,front)

static func palm_correction(sk: Skeleton3D, point: Vector3, padding: float) -> Vector3:
 var frame:=_frame(sk)
 var p:=frame.affine_inverse()*point
 var xy:=Vector2(p.x,p.y)
 var nearest:=xy.clamp(Vector2(-0.185,1.185),Vector2(0.185,1.485))
 var edge:=xy.distance_to(nearest)
 if edge>=padding:return Vector3.ZERO
 var front:=0.194+sqrt(maxf(0.0,padding*padding-edge*edge))
 return frame.basis*Vector3(0,0,maxf(0.0,front-p.z))

static func leg_segments(sk: Skeleton3D) -> Array:
 # Posed thigh, calf and boot envelopes. Combat presentation uses these;
 # the original passive/traversal skeleton never calls the melee solver.
 var result:Array=[]
 for side in ["r","l"]:
  var hip:=sk.get_bone_global_pose(sk.find_bone("thigh_"+side)).origin
  var knee:=sk.get_bone_global_pose(sk.find_bone("calf_"+side)).origin
  var ankle:=sk.get_bone_global_pose(sk.find_bone("foot_"+side)).origin
  var ball:=sk.get_bone_global_pose(sk.find_bone("ball_"+side)).origin
  result.append([hip,knee,0.135])
  result.append([knee,ankle,0.100])
  result.append([ankle,ball+(ball-ankle)*0.75,0.090])
 return result

static func segment_correction(point: Vector3, segments: Array, padding: float) -> Vector3:
 var moved:=point
 for segment in segments:
  var nearest:=Geometry3D.get_closest_point_to_segment(moved,segment[0],segment[1])
  var away:=moved-nearest
  var overlap:float=float(segment[2])+padding-away.length()
  if overlap>0.0:
   moved+=(away.normalized() if away.length()>0.00001 else Vector3(1 if moved.x>=0 else -1,0,0))*overlap
 return moved-point

static func safe_bend(sk: Skeleton3D, side: String, shoulder: Vector3, wrist: Vector3, forward: Vector3, adjacent: float, height: float, source: Vector3, avoid_other: bool = false, previous: Vector3 = Vector3.ZERO, weapon_pose: Transform3D = Transform3D.IDENTITY, weapon_kind: String = "", step_seconds: float = 1.0/60.0, palm_forward: Vector3 = Vector3.ZERO, neutral_spear_wrist: bool = false) -> Vector3:
 if height<0.0001:return source
 var frame:=_frame(sk)
 var inv:=frame.affine_inverse()
 var sign_side:=1.0 if side=="l" else -1.0
 var lateral:=(frame.basis*Vector3(sign_side,0,0)).slide(forward).normalized()
 var preferred:=(source+lateral*0.36).normalized()
 if avoid_other:
  preferred=(lateral+frame.basis*Vector3(0,-0.55,0)).slide(forward).normalized()
 if avoid_other and palm_forward.length_squared()>0.5:
  # A closed grip constrains the wrist as well as the contact point. Select
  # the elbow orbit behind the palm, instead of forcing both elbows lateral
  # and compensating with a backwards wrist.
  var wrist_elbow:=(wrist-palm_forward.normalized()*0.30-shoulder).slide(forward).normalized()
  if wrist_elbow.length_squared()>0.1:preferred=(wrist_elbow+lateral*0.20).normalized()
 if preferred.length_squared()<0.1:preferred=source
 var previous_bend:=previous.slide(forward).normalized()
 var has_previous:=previous.length_squared()>0.1 and previous_bend.length_squared()>0.1
 var other_side:="r" if side=="l" else "l"
 var other_elbow:=sk.get_bone_global_pose(sk.find_bone("lowerarm_"+other_side)).origin
 var other_wrist:=sk.get_bone_global_pose(sk.find_bone("hand_"+other_side)).origin
 var legs:=leg_segments(sk)
 var best:=preferred
 var best_score:=INF
 # A dense, deterministic angular search on the reach circle. A source
 # preference keeps counterbalance/follow-through, with no temporal lag that
 # would permit the arm to pass through a plate while a filter catches up.
 for i in range(-24,25):
  var angle:=i*PI/36.0
  var bend:=preferred.rotated(forward,angle)
  if has_previous:
   # Search a continuous elbow orbit around the last physical branch.
   # The target wrists remain exact; only bend-plane travel is bounded.
   var limit:=minf(PI,8.0*step_seconds)
   bend=previous_bend.rotated(forward,i/24.0*limit)
  var elbow:=shoulder+forward*adjacent+bend*height
  var score:=bend.distance_squared_to(preferred)*0.00030
  if avoid_other and palm_forward.length_squared()>0.5:
   var wrist_alignment:=(wrist-elbow).normalized().dot(palm_forward.normalized())
   # Penalize bending past 60 degrees; >90 is an anatomical reversal, not
   # a valid way to satisfy rigid hilt markers. Collision costs remain active.
   var flex:=maxf(0.0,(0.90 if neutral_spear_wrist else 0.50)-wrist_alignment)
   score+=flex*flex*(0.18 if neutral_spear_wrist else 0.035)
  if previous.length_squared()>0.1:
   var prior:=previous.slide(forward).normalized()
   score+=bend.distance_squared_to(prior)*0.0015
  for j in range(2,9):
   var p:=shoulder.lerp(elbow,j/8.0)
   var push:=_local_correction(inv*p,0.114)
   score+=push.length_squared()*4.0
  for j in range(9):
   var p:=elbow.lerp(wrist,j/8.0)
   var push:=_local_correction(inv*p,0.096)
   score+=push.length_squared()*5.0
   score+=segment_correction(p,legs,0.096).length_squared()*6.0
  if avoid_other:
   # Keep the fleshy proximal forearm and rigid cuff out of the opposite
   # forearm/hand. Grip markers themselves remain fixed on one rigid hilt.
   for j in range(9):
    var p:=elbow.lerp(wrist,j/10.0)
    var nearest:=Geometry3D.get_closest_point_to_segment(p,other_elbow,other_wrist)
    var intrusion:=maxf(0.0,0.170-0.035*j/10.0-p.distance_to(nearest))
    score+=intrusion*intrusion*7.0
  # Exclude the actual crossguard or spear butt from the forearm sweep.
  # Finger/shaft contact at the grip is intentional and not repelled.
  if weapon_kind in ["sword","spear"] or (weapon_kind=="axe" and avoid_other):
   var a:=weapon_pose*Vector3(-0.145,0.11,0) if weapon_kind=="sword" else weapon_pose*Vector3(0,-0.70,0)
   var b:=weapon_pose*Vector3(0.145,0.11,0) if weapon_kind=="sword" else weapon_pose*Vector3(0,-0.12,0)
   if weapon_kind=="axe":
    # The two-handed axe has a real lower haft, too. Previously it was
    # missing from the forearm avoidance cost while swords/spears had it.
    a=weapon_pose*Vector3(0,-0.23,0)
    b=weapon_pose*Vector3(0,0.075,0)
   var weapon_segments:Array=[[a,b]]
   if weapon_kind=="sword" and avoid_other:
    # Both hands can clear the guard while the lower hilt still goes
    # through a forearm. Test the real grip/pommel segment as well; never
    # repel the actual wrist/palm contact at the end of the forearm.
    weapon_segments.append([weapon_pose*Vector3(0,-0.285,0),weapon_pose*Vector3(0,0.075,0)])
   for segment in weapon_segments:
    for j in range(9):
     var p:=elbow.lerp(wrist,j/10.0)
     var nearest:=Geometry3D.get_closest_point_to_segment(p,segment[0],segment[1])
     var radius:=0.115-0.025*j/10.0
     var intrusion:=maxf(0.0,radius-p.distance_to(nearest))
     score+=intrusion*intrusion*8.0
  # Avoid an elbow collapsing inward across the sternum even if the palm
  # is far enough forward. No restriction is applied to the empty gait arm.
  var local_elbow:=inv*elbow
  var inward:=maxf(0.0,0.215-sign_side*local_elbow.x)
  score+=inward*inward*0.06
  if score<best_score:best_score=score;best=bend
 return best
