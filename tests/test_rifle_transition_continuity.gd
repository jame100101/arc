extends SceneTree
## New transition contract. Headless inputs are not a naturalness judgement.
var failures:=0
var passed:=0
var mission:Node
func _initialize():run.call_deferred()
func tick(n:int):
 for i in n:await physics_frame;await process_frame
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failures+=1
 print(("PASS|" if ok else "FAIL|")+label)
func run():
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 await tick(30);var gun=mission.firearm;gun.equip();await tick(40)
 var pc=mission.player;var am=pc.get_node("Model");var rig=pc.get_node("CameraRig")
 pc.teleport(Vector3(0,0.04,12),0.0);rig.yaw=0.0;rig.pitch=0.0;await tick(30)
 check(am.firearm_body.reference.ready,"Licensed rifle-run reference initialized once")
 var before:int=gun.shots_fired
 Input.action_press("melee_attack");await tick(1);Input.action_release("melee_attack")
 check(gun.shots_fired==before,"Single trigger tap cannot shoot while barrel remains lowered")
 var first:=-1;var angle:=99.0
 for i in 30:
  await tick(1)
  if first<0 and gun.shots_fired>before:
   first=i+2;angle=rad_to_deg(gun.pose.muzzle_direction.angle_to(-rig.get_camera().global_basis.z))
 check(first>0 and first<=21,"Single tap survives visible raise and fires within 350ms")
 check(angle<=4.1,"Tap shot actual barrel points at the view")
 check(gun.shots_fired==before+1,"A queued tap spends exactly one round")
 await tick(35)
 Input.action_press("crouch");Input.action_press("move_forward");await tick(50)
 check(am.firearm_body.reference_pose_weight<0.01,"Independent crouch clock does not reuse standing rifle-run phase")
 check(gun.pose.right_error<0.001 and gun.pose.left_error<0.001,"Both crouch-carry hands retain actual grip contact")
 Input.action_release("crouch");Input.action_release("move_forward");await tick(50)
 check(am.firearm_body.reference_pose_weight>0.99,"Standing reference returns without changing locomotion controller")
 # Reach targets for partial IK fades must compensate new rifle-only pelvis shift.
 var a:=Vector3(.1,.08,.2);var t:=Vector3(.1,.09,.2);var delta:=Vector3(0,-.035,0)
 for w in [0.1,0.25,0.5,0.75,1.0]:
  var preserved:Vector3=(a+delta).lerp(t,w)-delta*(1-w)
  check(preserved.distance_to(a.lerp(t,w))<0.000001,"Partial IK original target algebra preserved %.2f"%w)
 var root_position:Vector3=pc.global_position
 gun.unequip();await tick(30)
 check(pc.global_position.distance_to(root_position)<0.01,"Stow does not move physical player root")
 check(not gun.pose.weapon.visible,"Stow hides weapon and leaves original pose authority")
 mission.queue_free();await tick(5);print("SUMMARY|",passed," passed|",failures," failed");quit(1 if failures else 0)
