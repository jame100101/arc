extends SceneTree
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func ticks(n:int):
	for i in n:await physics_frame;await process_frame
func check(ok:bool,label:String):
	if ok:passed+=1
	else:failed+=1
	print(("PASS|" if ok else "FAIL|")+label)
func run():
	var mission:Node3D=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	var pc:PlayerController=mission.player;var gun:Node3D=mission.firearm;var target:Node3D=mission.melee.training_targets[0]
	await ticks(25);pc.teleport(Vector3(3.2,0.04,10.0),PI);await ticks(20);gun.equip();await ticks(35)
	var rig:CameraRig=pc.get_node("CameraRig")
	for i in 6:
		var d:Vector3=target.global_position+Vector3.UP*1.20-rig.get_camera().global_position
		rig.yaw=atan2(-d.x,-d.z);rig.pitch=atan2(d.y,Vector2(d.x,d.z).length());await ticks(15)
	for i in 12:
		if target.health<=0:break
		gun.request_fire();await ticks(10)
	check(target.health==0,"Finite live rifle shots can defeat full-health target")
	check(target.ragdoll.active,"Rifle lethal hit enters existing physical ragdoll")
	check(target.severed_region=="","Rifle context does not enable sword/axe limb severing")
	check(target.collision_layer==0,"Defeated target standing hitboxes disabled")
	check(gun.shots_fired>=8 and gun.ammo==24-gun.shots_fired,"Lethal sequence still conserves ammunition")
	var hits:int=target.hit_count
	check(not target.receive_hit(80,gun.shot_serial,Vector3.ZERO,{"weapon":"rifle"}),"Dead target rejects repeated hit")
	check(target.hit_count==hits,"Rejected hit does not increment damage events")
	await ticks(250)
	check(target.health==600 and not target.ragdoll.active and target.collision_layer==8,"Existing four-second target reset restores live skeleton")
	print("SUMMARY|",passed," passed|",failed," failed");quit(1 if failed else 0)
