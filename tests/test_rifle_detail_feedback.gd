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
func run():
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission;pc=mission.player;gun=mission.firearm
	await ticks(30);gun.equip();await ticks(30)
	var rig:CameraRig=pc.get_node("CameraRig")
	pc.teleport(Vector3(0,0.04,12),0.0);rig.yaw=0.0;rig.pitch=0.0;await ticks(35)
	check(gun.pose.weapon.has_node("WeaponDetail/EjectionOpening"),"Detailed receiver and ejection opening exist")
	check(gun.pose.weapon.get_node("WeaponDetail").get_child_count()>60,"Distinct receiver rail vent stock and control details")
	check(gun.pose.weapon.has_node("EjectionPort") and gun.pose.weapon.has_node("BoltRelease"),"Ejection and reload attachments exist")
	check(gun.effects.cases.size()==24,"Case pool is bounded and precreated")
	var n:int=gun.shots_fired;var ammo:int=gun.ammo
	Input.action_press("melee_attack");await ticks(1)
	check(gun.ammo==ammo,"Trigger does not shoot while barrel is lowered")
	var worst:=0.0;var shots:=0
	for i in 55:
		await ticks(1)
		if gun.shots_fired!=n:
			shots+=1;n=gun.shots_fired
			worst=maxf(worst,rad_to_deg(gun.pose.muzzle_direction.angle_to(-rig.get_camera().global_basis.z)))
	Input.action_release("melee_attack")
	check(shots>=3,"Held hip fire resumes after visible raise")
	check(worst<4.1,"Every hip-fire shot has barrel within 4 degrees of view")
	check(gun.dynamics.focus==0.0,"Level hip fire does not gain ADS precision")
	check(gun.effects.emitted==gun.shots_fired,"One physical case per accepted shot")
	check(gun.effects.active_cases()>0,"Spent cases remain visible briefly")
	await ticks(270)
	check(gun.effects.active_cases()==0,"Spent cases expire after four seconds")
	Input.action_press("move_forward");Input.action_press("sprint");await ticks(55)
	var speed:=Vector2(pc.velocity.x,pc.velocity.z).length()
	check(pc.is_sprinting and speed>6.0,"Rifle carry uses real sprint state and speed")
	check(gun.pose.sprint_weight>0.99,"Sprint carry pose reaches intended blend")
	check(gun.pose.right_error<0.01 and gun.pose.left_error<0.01,"Both hands retain rifle during sprint")
	Input.action_press("melee_attack");var first_shot_angle:=99.0;n=gun.shots_fired
	for i in 35:
		await ticks(1)
		if gun.shots_fired>n:
			first_shot_angle=rad_to_deg(gun.pose.muzzle_direction.angle_to(-rig.get_camera().global_basis.z));break
	check(gun.shots_fired>n and not pc.is_sprinting,"Shooting exits sprint before firing")
	check(first_shot_angle<4.1,"Sprint-to-hip first shot is leveled")
	Input.action_release("melee_attack");Input.action_release("move_forward");Input.action_release("sprint");await ticks(45)
	gun.ammo=0;gun.reserve=48
	check(gun.request_reload() and gun.pose.reload_empty,"Empty reload enters bolt-open sequence")
	var stages:={};var max_grip:=0.0
	for i in 215:
		await ticks(1);stages[gun.pose.reload_stage]=true
		if maxf(gun.pose.right_error,gun.pose.left_error)>max_grip:
			max_grip=maxf(gun.pose.right_error,gun.pose.left_error)
			if max_grip>.01:print("GRIP|",gun.pose.debug_state())
	check(stages.has("release_bolt"),"Empty reload includes deliberate bolt release")
	check(gun.ammo==24 and gun.reserve==24,"Empty reload transfers ammunition once at completion")
	check(max_grip<0.01,"Empty reload contact targets remain reachable")
	check(absf(gun.pose.weapon.get_node("WeaponDetail/BoltCarrier").position.z-0.105)<0.0001,"Bolt rests closed after reload")
	gun.ammo=10;gun.request_reload();await ticks(45);mission.get_node("FieldControls").set_menu_open(true)
	check(not gun.reloading and gun.ammo==10,"Cancelled reload does not create ammunition")
	mission.get_node("FieldControls").set_menu_open(false);await ticks(20)
	check(not gun.pose.flash.visible,"Menu clears gun flash")
	gun.ammo=0;Input.action_press("melee_attack");await ticks(2);Input.action_release("melee_attack");await ticks(30)
	check(not gun._queued_shot and not pc.melee_busy,"Empty click cannot leave an indefinite aiming lock")
	gun.ammo=4;gun.reserve=24;gun.request_reload();await ticks(30)
	Input.action_press("melee_attack");await ticks(2);Input.action_release("melee_attack")
	var before:int=gun.shots_fired;await ticks(210)
	check(gun.shots_fired==before and not gun._queued_shot,"Reload click does not create a delayed shot after release")
	for focused in [false,true]:
		if focused:Input.action_press("aim")
		else:Input.action_release("aim")
		for degrees in [-75.0,0.0,55.0]:
			rig.pitch=deg_to_rad(degrees);await ticks(45)
			gun.ammo=24;before=gun.shots_fired
			Input.action_press("melee_attack");await ticks(1);Input.action_release("melee_attack")
			var angle:=99.0
			for i in 28:
				await ticks(1)
				if gun.shots_fired>before:angle=rad_to_deg(gun.pose.muzzle_direction.angle_to(-rig.get_camera().global_basis.z));break
			check(gun.shots_fired==before+1,"Single click fires once at %s degrees, ADS %s"%[degrees,focused])
			check(angle<4.1,"Full camera pitch barrel aligned at %s degrees, ADS %s"%[degrees,focused])
	Input.action_release("aim")
	gun.reset_for_run();await ticks(2);check(gun.effects.active_cases()==0,"Run reset cleans all cases")
	print("METRICS|hip_max_angle_deg=",worst,"|sprint_speed_mps=",speed,"|sprint_first_shot_deg=",first_shot_angle,"|empty_reload_grip_m=",max_grip)
	mission.queue_free();await ticks(3)
	# Fixed-fps headless frames run faster than the audio mixing thread. Give
	# stopped polyphonic WAV playbacks one bounded real-time drain before the
	# process exits; this is test teardown only, not a gameplay delay.
	OS.delay_msec(100);await ticks(2)
	print("SUMMARY|",passed," passed|",failed," failed");quit(1 if failed else 0)
