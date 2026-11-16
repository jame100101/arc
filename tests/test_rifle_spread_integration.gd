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
func fire_once()->bool:
	for i in 45:
		if gun.request_fire():return true
		await ticks(1)
	return false
func run():
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission;pc=mission.player;gun=mission.firearm
	await ticks(30);gun.equip();await ticks(40)
	gun.spread_rng.seed=71110
	var rig:CameraRig=pc.get_node("CameraRig")
	var hip:float=gun.current_spread_degrees()
	check(absf(hip-2.0)<.01,"Actual stationary hip-fire cone is 2 degrees")
	check(await fire_once(),"Hip-fire accepts a real gameplay shot")
	check(absf(gun.last_spread_degrees-hip)<.01,"Shot uses the pre-shot hip spread")
	check(rad_to_deg(gun.last_shot_direction.angle_to(gun.last_view_direction))<=hip+.001,"Accepted shot direction is inside configured cone")
	check(gun.last_shot_direction.distance_to(gun.last_view_direction)>.001,"Hip shot no longer always center-perfect")
	var max_grip:=0.0;var max_raise:=0.0;var min_stock:=INF
	for s in 7:
		await ticks(10)
		check(await fire_once(),"Hip burst shot %d accepted"%(s+2))
		for i in 8:
			await ticks(1)
			max_grip=maxf(max_grip,maxf(gun.pose.right_error,gun.pose.left_error));max_raise=maxf(max_raise,gun.pose.aim_blend);min_stock=minf(min_stock,gun.pose.stock_clearance)
	check(max_raise<.50,"Hip burst keeps supported low-ready, never full ADS pose")
	check(gun.dynamics.focus==0,"Hip burst never grants ADS precision")
	check(max_grip<.01,"Both hands track moving recoil weapon during burst")
	check(min_stock>=.079,"Existing stock clearance guard retained during burst")
	check(gun.dynamics.bloom>0,"Actual burst accumulates bloom")
	await ticks(100)
	check(gun.dynamics.gun==Vector2.ZERO and gun.dynamics.chest==Vector2.ZERO and gun.dynamics.hips==Vector2.ZERO,"Real recoil channels settle without perpetual jitter")
	check(absf(gun.current_spread_degrees()-hip)<.01,"Hip cone recovers after release")
	Input.action_press("aim");await ticks(4)
	check(gun.dynamics.focus>0 and gun.dynamics.focus<1,"ADS precision interpolates during raise")
	check(gun.current_spread_degrees()<hip and gun.current_spread_degrees()>.22,"Raise has intermediate real cone")
	await ticks(35)
	var ads:float=gun.current_spread_degrees()
	check(absf(ads-.22)<.01 and ads<hip*.2,"Settled ADS has distinct tighter cone")
	check(await fire_once(),"ADS accepts real gameplay shot")
	check(absf(gun.last_spread_degrees-ads)<.01,"Accepted ADS shot uses narrow cone")
	await ticks(2)
	check(gun.pose.recoil_gun>0.1 and gun.pose.gaze_error>.001,"A shot breaks rigid head-to-muzzle sight lock")
	await ticks(8)
	check(gun.dynamics.bloom>0,"ADS bloom persists beyond fire interval")
	check(await fire_once() and gun.last_spread_degrees>ads,"Next ADS shot uses accumulated real bloom")
	await ticks(90)
	check(gun.pose.gaze_error<.001,"Head returns to sight line after recoil settles")
	Input.action_press("crouch");await ticks(35)
	check(pc.is_crouched and gun.current_spread_degrees()<ads,"Actual crouch influences cone")
	Input.action_release("crouch");await ticks(30)
	Input.action_press("move_left");await ticks(20)
	check(Vector2(pc.velocity.x,pc.velocity.z).length()>1 and gun.current_spread_degrees()>ads+.1,"Actual grounded movement broadens aimed cone")
	Input.action_release("move_left");await ticks(40)
	rig.yaw+=.12;await ticks(2)
	check(gun.dynamics.turn_load>0 and gun.current_spread_degrees()>ads,"Rapid camera turn briefly broadens cone")
	await ticks(80)
	check(absf(gun.current_spread_degrees()-ads)<.01,"Turn spread recovers")
	gun.cancel();await ticks(1)
	check(gun.dynamics.bloom==0 and gun.dynamics.gun==Vector2.ZERO,"Cancel clears firing carryover")
	print("METRICS|hip=",hip,"|ads=",ads,"|max_grip_m=",max_grip,"|hip_raise_max=",max_raise,"|min_stock_clearance_m=",min_stock)
	mission.queue_free();await ticks(3);print("SUMMARY|",passed," passed|",failed," failed");quit(1 if failed else 0)
