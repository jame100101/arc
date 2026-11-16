extends SceneTree
var mission:Node3D
var gun:Node3D
var pc:PlayerController
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if ok:passed+=1
	else:failed+=1
	print(("PASS|" if ok else "FAIL|")+label)
func ticks(n:int):
	for i in n:await physics_frame;await process_frame
func ready_rifle():
	for action in ["interact","melee_attack","aim","move_forward","crouch"]:Input.action_release(action)
	pc.teleport(Vector3(3.2,0.04,10),PI)
	pc.get_node("CameraRig").yaw=PI;pc.get_node("CameraRig").pitch=-0.04
	await ticks(30)
	if not gun.equipped:gun.equip()
	await ticks(35)
	gun.ammo=8;gun.reserve=32
func run():
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission;pc=mission.player;gun=mission.firearm
	await ticks(25);await ready_rifle()
	check(not mission.melee.equip_weapon("sword") and gun.equipped,"Unowned melee request cannot remove rifle")
	for state in [PlayerController.State.AIR,PlayerController.State.ROLL,PlayerController.State.TRAVERSE]:
		gun.request_reload();await ticks(18);pc.state=state
		# Explicit authority state fixture, not a traversal animation test.
		gun._physics_process(1.0/60.0)
		check(not gun.reloading and gun.ammo==8 and gun.reserve==32,"Traversal authority cancels reload without transfer: "+str(state))
		check(not gun.request_fire(),"Traversal authority blocks firing: "+str(state))
		await ready_rifle()
	gun.request_reload();await ticks(15);Input.action_press("interact");await ticks(2)
	check(not gun.reloading and gun.ammo==8,"Interaction cancels reload immediately")
	Input.action_release("interact");await ticks(10)
	gun.request_reload();await ticks(15);mission.get_node("FieldVitals").health=0;await ticks(2)
	check(not gun.reloading and not gun.request_fire() and gun.ammo==8,"Death cancels reload and denies firing")
	mission.get_node("FieldVitals").reset_for_run();await ready_rifle()
	gun.request_reload();await ticks(15);mission.completed=true;await ticks(2)
	check(not gun.reloading and not gun.request_fire() and gun.ammo==8,"Completed mission cancels reload and denies firing")
	mission.completed=false;await ready_rifle()
	# Aim the actual original gameplay camera at a real target, then fire
	# through the public authority method rather than the ray helper.
	var rig:CameraRig=pc.get_node("CameraRig");var target:Node3D=mission.melee.training_targets[0]
	for i in 6:
		var delta:Vector3=target.global_position+Vector3.UP*1.25-rig.get_camera().global_position
		rig.yaw=atan2(-delta.x,-delta.z);rig.pitch=atan2(delta.y,Vector2(delta.x,delta.z).length())
		await ticks(15)
	var health:int=target.health
	gun.request_fire();await ticks(17)
	check(gun.request_fire(),"Live camera-aligned shot is accepted after raise")
	check(target.health==health-80,"Actual camera-to-muzzle path damages target")
	await ticks(15)
	var shots:int=gun.shots_fired
	rig.yaw+=PI;await ticks(1)
	check(not gun.request_fire() or gun.shots_fired==shots,"Unaligned 180-degree camera turn cannot fire backward")
	await ready_rifle()
	gun.ammo=1;gun.reserve=0
	Input.action_press("melee_attack");await ticks(45);Input.action_release("melee_attack")
	check(gun.ammo==0,"Holding fire with one round cannot produce negative ammo")
	await ticks(10);check(gun.recoil==0.0,"Repeated empty trigger does not accumulate recoil")
	gun.unequip();pc.teleport(Vector3(3.2,0.04,10),PI);await ticks(20)
	var before:=pc.global_position
	var e:=InputEventKey.new();e.keycode=KEY_R;e.physical_keycode=KEY_R;e.pressed=true;Input.parse_input_event(e);await ticks(2);e=e.duplicate();e.pressed=false;Input.parse_input_event(e)
	check(pc.global_position.distance_to(before)>1.0,"Original R respawn retained when rifle unequipped")
	print("SUMMARY|",passed," passed|",failed," failed");quit(1 if failed else 0)
