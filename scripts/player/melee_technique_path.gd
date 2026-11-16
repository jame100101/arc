class_name MeleeTechniquePath
extends RefCounted
## Actor coordinates: +X left, +Z forward, +Y up.
## Deliberate technique geometry, not independent hand rotations.
const Timing=preload("res://scripts/player/melee_attack_timing.gd")

static func frame(center:Vector3, axis:Vector3, broad_face:Vector3)->Transform3D:
 var y:=axis.normalized()
 var z:=broad_face.slide(y).normalized()
 var x:=y.cross(z).normalized()
 return Transform3D(Basis(x,y,x.cross(y)),center)

static func weapon_pose(kind:String, phase:String, p:float)->Transform3D:
 var idle:Transform3D
 var load:Transform3D
 var finish:Transform3D
 var guard:Transform3D
 if kind=="sword":
  var load_axis:=Vector3(-.35,.91,.22).normalized()
  var end_axis:=Vector3(.55,-.55,.63).normalized()
  # +X edge leads throughout the short arc; broad face is its plane normal.
  var normal:=end_axis.cross(load_axis).normalized()
  idle=frame(Vector3(-.06,1.37,.38),Vector3(-.17,.92,.35),normal)
  load=frame(Vector3(-.24,1.68,.40),load_axis,normal)
  finish=frame(Vector3(.14,1.18,.50),end_axis,normal)
  guard=frame(Vector3(-.03,1.50,.38),Vector3(-.12,.98,.15),normal)
 elif kind=="axe":
  # Raised axe presents its cutting edge forward, never its broad flat face.
  var normal:=Vector3.LEFT
  idle=frame(Vector3(-.12,1.38,.39),Vector3(0,.94,.34),normal)
  load=frame(Vector3(-.12,1.73,.36),Vector3(0,.98,-.20),normal)
  finish=frame(Vector3(-.12,1.23,.52),Vector3(0,-.55,.84),normal)
  guard=frame(Vector3(-.12,1.48,.38),Vector3(0,.99,.10),normal)
 else:
  # Right hand thrust; short thrust, no unimplemented sliding support hand.
  # Long butt remains beside the torso. Point advances before the body.
  idle=frame(Vector3(-.41,1.29,.25),Vector3(.12,.42,.90),Vector3.UP)
  load=frame(Vector3(-.43,1.29,.15),Vector3(.14,.06,1),Vector3.UP)
  finish=frame(Vector3(-.35,1.30,.40),Vector3(.16,.035,1),Vector3.UP)
  guard=frame(Vector3(-.40,1.40,.29),Vector3(.12,.88,.47),Vector3.FORWARD)
 if phase=="windup":
  var t:=smoothstep(0.0,1.0,p)
  var result:=idle.interpolate_with(load,t)
  result.origin.y-=.025*sin(t*PI)
  return result
 if phase=="attack":
  var t:=Timing.attack_progress(kind,p,"weapon")
  var result:=load.interpolate_with(finish,t)
  # Hands extend in front of the chest through impact. The blade traverses
  # one cutting plane; there is no late alternate corridor or camera-facing roll.
  result.origin.z+=sin(t*PI)*(.065 if kind!="spear" else .012)
  return result
 if phase=="recovery":
  var t:=smoothstep(.08,1.0,p)
  var result:=finish.interpolate_with(idle,t)
  # Retain extension while rotating away, then return to guard.
  result.origin=finish.origin.lerp(idle.origin,t*t)
  result.origin.z+=.025*sin(t*PI)
  return result
 if phase=="block":return guard
 return idle
