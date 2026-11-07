extends SceneTree
## Deterministic target-only fixture. Live sweep authority and all no-sound
## cases remain in test_retained_melee_no_audio.gd.
const Target = preload("res://scripts/game/melee_target.gd")
class ContactFixture extends Node3D:
 var player := Node3D.new()
 var impacts := 0
 func impact(_point: Vector3, _color: Color) -> void:
  impacts += 1
var passed := 0
var failed := 0
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + label)
func _initialize() -> void: run.call_deferred()
func run() -> void:
 var combat := ContactFixture.new()
 root.add_child(combat);combat.add_child(combat.player)
 var target := Target.new();target.combat=combat;combat.add_child(target)
 target.set_physics_process(false)
 var body_rest: Transform3D = target.transform
 var shape_rest: Array[Transform3D] = []
 for child in target.get_children():
  if child is CollisionShape3D: shape_rest.append(child.transform)
 var attack_id := 0
 for hz in [30,60,120]:
  for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT]:
   target.reset_target();combat.player.position=-direction*2.0;attack_id+=1
   check(target.receive_hit(140,attack_id,target.to_global(Vector3(0.28,1.4,0.15))),"Accept contact @%d %s" % [hz,direction])
   check(target._plate_root.rotation.length()>0.04 and target._plate_root.position.distance_to(target.PLATE_REST)>0.005,"Immediate visible contact recoil")
   check(target.plate.material_override.albedo_color.is_equal_approx(target.CONTACT_COLOR),"Immediate brief contact flash")
   var contact_pose: Transform3D = target._plate_root.transform
   var impacts: int = combat.impacts
   var health: int = target.health
   check(not target.receive_hit(140,attack_id,Vector3.ZERO) and target.health==health and combat.impacts==impacts and target._plate_root.transform.is_equal_approx(contact_pose),"Duplicate cannot reset recoil or create damage/impact")
   var aligned := true
   var fixed := true
   var bounded := true
   var peak := 0.0
   for tick in range(hz):
    target._physics_process(1.0/float(hz))
    aligned=aligned and target._plate_collision.transform.is_equal_approx(target._plate_root.transform)
    fixed=fixed and target.transform.is_equal_approx(body_rest)
    var shape_index := 0
    for child in target.get_children():
     if child is CollisionShape3D:
      if child!=target._plate_collision:fixed=fixed and child.transform.is_equal_approx(shape_rest[shape_index])
      shape_index+=1
    peak=maxf(peak,target._plate_root.rotation.length())
    bounded=bounded and peak<0.22 and target._plate_root.position.distance_to(target.PLATE_REST)<0.019
   check(aligned and fixed,"Plate collision aligned; body/head/stem stationary throughout recoil")
   check(bounded and peak>0.08,"Legible bounded recoil at %d Hz" % hz)
   check(target._plate_root.rotation.is_zero_approx() and target._plate_root.position.is_equal_approx(target.PLATE_REST) and target.plate.material_override.albedo_color.is_equal_approx(target.PLATE_COLOR),"Exact settled pose and color")
 combat.player.position=Vector3(0,0,2)
 target.reset_target();attack_id+=1
 target.receive_hit(140,attack_id,target.to_global(Vector3(-0.3,1.15,0.15)))
 var left_torque: float = target._contact_recoil.y
 target.reset_target();attack_id+=1
 target.receive_hit(140,attack_id,target.to_global(Vector3(0.3,1.15,0.15)))
 check(left_torque*target._contact_recoil.y<0.0,"Opposite contact positions twist plate in opposite directions")
 target.reset_target()
 check(target._contact_recoil.is_zero_approx() and target._contact_translation.is_zero_approx() and target._recoil_elapsed==target.RECOIL_DURATION and target._plate_collision.transform.is_equal_approx(target._plate_root.transform),"Reset clears active response and restores alignment immediately")
 var impacts: int = combat.impacts
 check(not target.receive_hit(0,attack_id+1,Vector3.ZERO) and combat.impacts==impacts and target._recoil_elapsed==target.RECOIL_DURATION,"Zero damage cannot trigger feedback")
 target.health=0
 check(not target.receive_hit(140,attack_id+2,Vector3.ZERO) and combat.impacts==impacts and target._recoil_elapsed==target.RECOIL_DURATION,"Disabled target rejects feedback")
 combat.queue_free()
 await process_frame
 print("RESULT|TARGET_RESPONSE|passed=%d|failed=%d" % [passed,failed])
 quit(1 if failed else 0)
