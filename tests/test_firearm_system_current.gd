extends SceneTree
var mission:Node3D
var gun:Node3D
var pc:PlayerController
var passed:=0
var failed:=0
var audio_nodes:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if ok:passed+=1
	else:failed+=1
	print(("PASS|" if ok else "FAIL|")+label)
func ticks(n:int):
	for i in n:await physics_frame;await process_frame
func key(k:Key):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=true;Input.parse_input_event(e)
	await ticks(1);e=e.duplicate();e.pressed=false;Input.parse_input_event(e);await ticks(1)
func run():
	Engine.physics_ticks_per_second=60
	node_added.connect(func(n:Node):
		if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:audio_nodes+=1)
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	pc=mission.player;gun=mission.firearm
	await ticks(25)
	check(not gun.equipped,"Rifle starts unequipped")
	check(gun.pickup_from(gun.targets[0]),"Rifle acquisition fixture grants owned inventory before shot regression")
	await key(KEY_5);await ticks(30)
	check(gun.equipped,"Actual 5 equips rifle")
	print("POSE|",gun.get_state())
	check(gun.pose.pose_ready,"Both hands acquire rigid rifle")
	check(gun.pose.right_error<0.002 and gun.pose.left_error<0.002,"Both palm markers agree within 2mm")
	check(gun.pose.reach_error<0.002,"No reach clamping needed at ready")
	var model:Node=pc.get_node("Model");var lengths:={}
	for side in ["l","r"]:
		for bone in ["lowerarm_","hand_"]:
			var b:int=model.skeleton.find_bone(bone+side);lengths[b]=model.skeleton.get_bone_rest(b).origin.length()
	var before:int=gun.ammo
	check(not gun.request_fire() and gun.ammo==before,"Low-ready shot waits for actual level barrel")
	# Revised visible raise is 0.22s; public requests retain a 0.30s preparation window.
	await ticks(17)
	check(gun.request_fire(),"First shot accepted after revised visible raise")
	check(gun.ammo==before-1,"Shot spends one finite round")
	check(not gun.request_fire(),"Immediate repeated fire rejected by cadence")
	await ticks(2);check(gun.pose.flash.visible,"Muzzle flash exists briefly")
	await ticks(10);check(not gun.pose.flash.visible,"Muzzle flash expires")
	check(gun.recoil==0.0,"Recoil decays rather than accumulates forever")
	var pos:=pc.global_position
	await key(KEY_R)
	check(gun.reloading,"Actual R starts reload")
	check(pc.global_position.distance_to(pos)<0.01,"R reload does not respawn equipped player")
	var old_ammo:int=gun.ammo;var old_reserve:int=gun.reserve
	check(not gun.request_reload(),"Repeated reload cannot restart timer")
	await ticks(40)
	check(gun.ammo==old_ammo and gun.reserve==old_reserve,"Reload does not grant ammo early")
	check(not gun.request_fire(),"Firing blocked during reload")
	var controls:Node=mission.get_node("FieldControls")
	controls.set_menu_open(true)
	check(not gun.reloading and gun.ammo==old_ammo and gun.reserve==old_reserve,"Menu cancels reload without ammo transfer")
	check(not gun.pose.flash.visible and gun.recoil==0.0,"Menu clears transient flash and recoil")
	controls.set_menu_open(false);await ticks(20)
	check(not gun.reloading,"Resume cannot restart cancelled reload")
	check(gun.request_reload(),"New deliberate reload accepted")
	var max_error:=0.0;var length_error:=0.0
	for i in ceili(gun.RELOAD_SECONDS*60)+8:
		await ticks(1)
		max_error=maxf(max_error,maxf(gun.pose.left_error,gun.pose.right_error))
		for b in lengths:length_error=maxf(length_error,absf(model.skeleton.get_bone_pose_position(b).length()-float(lengths[b])))
	check(gun.ammo==gun.CAPACITY and gun.reserve==old_reserve-(gun.CAPACITY-old_ammo),"Completed reload commits one exact transfer")
	check(max_error<0.005,"Hands reachable throughout complete reload")
	check(length_error<0.0001,"Arm local bone lengths remain unchanged")
	print("METRICS|reload_max_grip_error=",max_error,"|bone_length_error=",length_error)
	gun.ammo=0
	check(not gun.request_fire(),"Empty magazine cannot fire")
	gun.reserve=0
	check(not gun.request_reload(),"No reserve cannot reload")
	gun.ammo=10;gun.reserve=15
	check(gun.request_reload(),"Partial reserve reload accepted")
	await ticks(ceili(gun.RELOAD_SECONDS*60)+8)
	check(gun.ammo==24 and gun.reserve==1,"Reload conserves finite total rounds")
	# Real physics target and world cover, not mocked hit acceptance.
	var target:Node3D=mission.melee.training_targets[0]
	pc.teleport(Vector3(3.2,0.04,10),PI);await ticks(30)
	var start:=Vector3(3.2,1.20,11.0);var aim:=Vector3(3.2,1.20,15.0)
	var health:int=target.health;gun.shot_serial+=1;gun.resolve_shot(start,aim)
	check(target.health==health-gun.DAMAGE,"Real hitscan reaches skeletal training target")
	var wall:=StaticBody3D.new();wall.collision_layer=1;var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(1,2,0.15);shape.shape=box;wall.add_child(shape);mission.add_child(wall);wall.position=Vector3(3.2,1.0,12.5)
	await ticks(2);health=target.health;gun.shot_serial+=1;var hit:Dictionary=gun.resolve_shot(start,aim)
	check(target.health==health and hit.get("collider")==wall,"Muzzle ray stops at real world cover")
	wall.position.z=10.5;await ticks(2);gun.shot_serial+=1;hit=gun.resolve_shot(start,aim)
	check(target.health==health and hit.get("collider")==wall,"Shoulder-to-muzzle check blocks gun protruding through wall")
	wall.queue_free();await ticks(3)
	gun.ammo=5;gun.request_reload();await ticks(20);await key(KEY_5);await ticks(80)
	check(not gun.equipped and not gun.reloading and gun.ammo==5,"Unequip cancels reload without ammo gift")
	await key(KEY_5);await ticks(30)
	Input.action_press("melee_attack");await ticks(1);controls.set_menu_open(true);controls.set_menu_open(false)
	var shots:int=gun.shots_fired;await ticks(30)
	check(gun.shots_fired==shots,"Held fire across menu requires release")
	Input.action_release("melee_attack");await ticks(3)
	Input.action_press("melee_attack");await ticks(30);Input.action_release("melee_attack")
	check(gun.shots_fired>shots and gun.shots_fired-shots<=4,"Held auto fire obeys finite cadence")
	await ticks(20);check(gun.recoil==0.0 and not gun.pose.flash.visible,"Stopped firing clears effects")
	for item in mission.melee.targets:mission.melee.pickup_from(item)
	mission.melee.equip_weapon("sword");await ticks(85)
	check(not gun.equipped and mission.melee.main_hand=="sword","Existing melee switch restores sword")
	await key(KEY_5);await ticks(25);await key(KEY_F);await ticks(80)
	check(not gun.equipped,"F stows rifle")
	check(audio_nodes<=1,"Only requested reusable rifle audio emitter")
	mission.restart_run();await ticks(20)
	check(not gun.equipped and gun.ammo==24 and gun.reserve==96,"Run restart restores issued loadout")
	print("SUMMARY|",passed," passed|",failed," failed")
	quit(1 if failed else 0)
