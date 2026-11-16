class_name HumanoidRagdoll
extends Node3D
## Only the two training mannequins use this component. Jolt owns all body
## integration: the skeleton is driven by PhysicalBoneSimulator3D, not tweens.
const SeverMesh = preload("res://scripts/game/humanoid_sever_mesh.gd")
const BODY_LAYER := 16
const WORLD_MASK := 3
var skeleton: Skeleton3D
var simulator: PhysicalBoneSimulator3D
var bodies: Dictionary = {}
var active := false
var severed_region := ""
var sever_state: Dictionary = {}
var _generation := 0
var _body_specs: Dictionary = {}

func setup(sk: Skeleton3D) -> void:
 skeleton=sk
 _build_simulator()

func _build_simulator() -> void:
 simulator=PhysicalBoneSimulator3D.new();simulator.name="TrainingRagdollSimulator";skeleton.add_child(simulator)
 _add_body("pelvis","spine_01",0.16,12.0)
 _add_body("spine_02","neck_01",0.16,18.0)
 _add_body("Head","",0.115,4.0,Vector3(0,0.12,0))
 for side in ["l","r"]:
  _add_body("upperarm_"+side,"lowerarm_"+side,0.065,2.0)
  _add_body("lowerarm_"+side,"hand_"+side,0.055,1.5)
  _add_body("thigh_"+side,"calf_"+side,0.09,7.0)
  _add_body("calf_"+side,"foot_"+side,0.065,4.0)
  _add_body("foot_"+side,"ball_"+side,0.055,1.0)
 simulator.physical_bones_stop_simulation()

func _add_body(bone_name: String,end_name: String,radius: float,body_mass: float,extra:=Vector3.ZERO) -> void:
 _body_specs[bone_name]=[end_name,radius,body_mass,extra]
 var bone:=skeleton.find_bone(bone_name)
 var a:=skeleton.get_bone_global_rest(bone)
 var endpoint:=skeleton.get_bone_global_rest(skeleton.find_bone(end_name)).origin if end_name!="" else a.origin+extra
 var local_end:=a.affine_inverse()*endpoint
 var pb:=PhysicalBone3D.new();pb.name="Physics_"+bone_name;simulator.add_child(pb);pb.set("bone_name",bone_name)
 pb.body_offset=Transform3D(Basis(Quaternion(Vector3.UP,local_end.normalized())),local_end*0.5)
 pb.joint_offset=pb.body_offset.affine_inverse()
 pb.joint_type=PhysicalBone3D.JOINT_TYPE_NONE if bone_name=="pelvis" else PhysicalBone3D.JOINT_TYPE_CONE
 if bone_name!="pelvis":
  pb.set("joint_constraints/swing_span",55.0 if bone_name.begins_with("upperarm") else 35.0)
  pb.set("joint_constraints/twist_span",25.0 if bone_name.begins_with("upperarm") else 15.0)
 if bone_name.begins_with("calf_"):
  # The source knee flexes around bone X. Native hinge local Z maps to X;
  # unlike a generic cone this permits flexion without twisting the calf.
  # Configure the frame first: setting joint_type creates the native joint.
  pb.joint_offset=pb.body_offset.affine_inverse()*Transform3D(Basis(Vector3.UP,PI*0.5),Vector3.ZERO)
  pb.joint_type=PhysicalBone3D.JOINT_TYPE_HINGE
  pb.set("joint_constraints/angular_limit_enabled",true)
  pb.set("joint_constraints/angular_limit_lower",-130.0)
  pb.set("joint_constraints/angular_limit_upper",10.0)
 pb.mass=body_mass;pb.friction=0.9;pb.bounce=0.0;pb.linear_damp=0.5;pb.angular_damp=1.5
 # Native swept collision protects thin limbs at low physics tick rates.
 PhysicsServer3D.body_set_enable_continuous_collision_detection(pb.get_rid(),true)
 pb.collision_layer=0;pb.collision_mask=0
 var cs:=CollisionShape3D.new();var shape:=CapsuleShape3D.new()
 shape.radius=radius;shape.height=maxf(radius*2.0,local_end.length());cs.shape=shape;pb.add_child(cs)
 bodies[bone_name]=pb

func start(region: String,point: Vector3,impulse: Vector3) -> void:
 if active:return
 active=true;severed_region=region;_generation+=1
 var generation:=_generation
 # Starting from a deferred callback avoids mutating physics spaces while
 # the accepted weapon query is still on the stack.
 _start_deferred.call_deferred(generation,point,impulse)

func _start_deferred(generation: int,point: Vector3,impulse: Vector3) -> void:
 if generation!=_generation or not active:return
 skeleton.force_update_all_bone_transforms()
 var excluded: Array[int]=[]
 if severed_region!="":
  sever_state=SeverMesh.detach(skeleton,severed_region,self,impulse)
  excluded.assign(sever_state.get("removed_bones",[]))
  if sever_state.is_empty():severed_region=""
 # Godot's selected-bone simulation includes descendants. Remove the
 # severed physical subtree entirely instead of retaining invisible mass.
 for name in bodies.keys():
  if excluded.has(skeleton.find_bone(name)):
   var removed:PhysicalBone3D=bodies[name]
   simulator.remove_child(removed);removed.queue_free();bodies.erase(name)
 var active_names: Array[StringName]=[]
 for name in bodies:
  var pb:PhysicalBone3D=bodies[name]
  if excluded.has(skeleton.find_bone(name)):
   pb.collision_layer=0;pb.collision_mask=0
  else:
   pb.collision_layer=BODY_LAYER;pb.collision_mask=WORLD_MASK;active_names.append(StringName(name))
 simulator.physical_bones_start_simulation(active_names)
 var nearest: PhysicalBone3D
 var nearest_distance:=INF
 for name in active_names:
  var pb:PhysicalBone3D=bodies[String(name)]
  var d:=pb.global_position.distance_squared_to(point)
  if d<nearest_distance:nearest_distance=d;nearest=pb
 if is_instance_valid(nearest):nearest.apply_impulse(impulse,point-nearest.global_position)

func reset_ragdoll() -> void:
 _generation+=1;active=false
 if is_instance_valid(simulator):simulator.physical_bones_stop_simulation()
 for pb:PhysicalBone3D in bodies.values():
  pb.collision_layer=0;pb.collision_mask=0;pb.linear_velocity=Vector3.ZERO;pb.angular_velocity=Vector3.ZERO
 SeverMesh.restore(sever_state)
 sever_state.clear();severed_region=""
 # Rebinding only the missing bones leaves native parent-joint registration
 # stale after a sever/reset cycle. Retire the entire stopped simulator and
 # recreate its ordered tree once, from canonical source bone poses.
 if is_instance_valid(simulator):
  skeleton.remove_child(simulator)
  simulator.queue_free()
 bodies.clear()
 skeleton.reset_bone_poses()
 skeleton.force_update_all_bone_transforms()
 _build_simulator()

func state() -> Dictionary:
 return {"active":active,"severed_region":severed_region,"physical_bones":bodies.size(),"fragment_count":1 if is_instance_valid(sever_state.get("fragment")) else 0,"source_triangles":sever_state.get("source_triangles",0),"retained_triangles":sever_state.get("retained_triangles",0),"detached_triangles":sever_state.get("detached_triangles",0),"cap_triangles":sever_state.get("cap_triangles",0)}
