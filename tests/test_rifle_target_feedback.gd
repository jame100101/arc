extends SceneTree
var passed:=0
var failed:=0
func ticks(n:int):
	for i in n:await physics_frame;await process_frame
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if ok:passed+=1
	else:failed+=1
	print(("PASS|" if ok else "FAIL|")+label)
func bone_point(target:Node3D,name:String) -> Vector3:
	return target.skeleton.global_transform*target.skeleton.get_bone_global_pose(target._bones[name]).origin
func run():
	var target:Node3D=load("res://scripts/game/melee_target.gd").new();root.add_child(target)
	target.set_physics_process(false)
	var point:=bone_point(target,"upperarm_l")
	var ctx:={"weapon":"rifle","direction":Vector3.RIGHT}
	check(target.receive_hit(75,100,point,ctx),"Accept rifle impact")
	check(target.rifle_impacts.size()==1,"One localized effect per accepted rifle hit")
	var effect:Node3D=target.rifle_impacts[0];effect.set_process(false)
	check(effect.global_position.distance_to(point)<0.02,"Impact starts at actual ray contact")
	check(effect.flecks.size()==6 and effect.get_child_count()==8,"Fixed eight visual meshes, no particle emitter")
	check(target.last_hit_bone=="upperarm_l","Contact maps to actual left arm")
	var left:Quaternion=target.skeleton.get_bone_pose_rotation(target._bones["upperarm_l"])
	target._rifle_hit=false;target._pose_frame(0.0)
	var plain:Quaternion=target.skeleton.get_bone_pose_rotation(target._bones["upperarm_l"])
	check(left.angle_to(plain)>0.10,"Rifle adds localized struck-arm flinch")
	var recoil:Vector3=target._contact_recoil
	check(not target.receive_hit(75,100,point,ctx) and target.rifle_impacts.size()==1,"Duplicate shot adds no damage or visual")
	target.receive_hit(75,101,point,{"weapon":"rifle","direction":Vector3.LEFT})
	check(target._contact_recoil.z*recoil.z<0,"Supplied bullet direction reverses lateral reaction")
	# Contact follows animated bones, not an unrelated static world position.
	var old:Vector3=effect.global_position
	target.position+=Vector3(0.25,0.1,0);effect._update_visual()
	check(effect.global_position.distance_to(old)>0.2,"Contact follows translated skeleton")
	for hz in [30,60,120]:
		target.reset_target();target.receive_hit(75,200+hz,bone_point(target,"spine_03"),ctx)
		var burst:Node3D=target.rifle_impacts[0];burst.set_process(false)
		for i in int(ceil(0.50*hz)):burst._process(1.0/float(hz))
		check(not burst.is_queued_for_deletion() and not burst.ring.visible and burst.core.visible,"Flash expires but contact mark persists at %d Hz"%hz)
		check(burst.core.material_override==burst.mark_material and burst.mark_material.albedo_color.a>0.99,"Persistent non-emissive mark replaces flash at %d Hz"%hz)
		var mark_position:Vector3=burst.global_position
		target.position+=Vector3(0.1,0,0);burst._update_visual()
		check(burst.global_position.distance_to(mark_position)>0.09,"Persistent mark follows bone at %d Hz"%hz)
		for i in int(ceil(3.55*hz)):burst._process(1.0/float(hz))
		check(burst.is_queued_for_deletion(),"Mark expires after four seconds at %d Hz"%hz)
		target.reset_target()
	target.max_health=100000;target.reset_target()
	for i in 30:target.receive_hit(1,300+i,bone_point(target,"spine_03"),ctx)
	check(target.rifle_impacts.size()==8,"Rapid fire caps retained effects at eight")
	var count:=0
	for child in target.get_children():
		if child.get_script()==load("res://scripts/game/rifle_target_impact.gd"):count+=1
	check(count==8,"Cap removes older bursts and marks from scene immediately")
	var meshes:=0
	for burst in target.rifle_impacts:meshes+=burst.get_child_count()
	check(meshes==64,"Persistent marks preserve total 64-mesh cap")
	target.reset_target()
	check(target.rifle_impacts.is_empty() and not target._rifle_hit,"Reset clears all bursts and localized reaction state")
	target.receive_hit(100000,999,bone_point(target,"upperarm_l"),ctx)
	check(target.ragdoll.active and target.severed_region=="" and target.collision_layer==0,"Lethal rifle preserves intact ragdoll and disabled hitboxes")
	check(not target.receive_hit(10,1000,point,ctx),"Dead target rejects new visual/damage events")
	# Regression for the visually observed detached mark on the ragdoll.
	# Single-bone anchors do not guarantee a mark lies on multi-weight skin;
	# all temporary marks must retire immediately when the target dies.
	check(target.rifle_impacts.is_empty(),"Death immediately clears all temporary training marks")
	var orphan_effects:=0
	for child in target.get_children():
		if child.get_script()==load("res://scripts/game/rifle_target_impact.gd"):orphan_effects+=1
	check(orphan_effects==0,"No impact visual remains attached to dead target")
	var start_y:float=target.ragdoll.bodies["pelvis"].global_position.y
	await ticks(60)
	check(target.ragdoll.active and target.ragdoll.bodies["pelvis"].global_position.y<start_y-0.20,"Original physical ragdoll still falls after mark retirement")
	check(target.rifle_impacts.is_empty(),"Marks do not reappear during actual ragdoll fall")

	target.reset_target();target.max_health=600;target.reset_target()
	target.receive_hit(20,1001,bone_point(target,"upperarm_l"),{"weapon":"sword"})
	check(target.rifle_impacts.is_empty(),"Melee creates no rifle burst")
	target.queue_free();await process_frame
	print("SUMMARY|",passed," passed|",failed," failed");quit(1 if failed else 0)
