extends SceneTree
var mission:Node3D
var gun:Node3D
var pc:PlayerController
var failures:=0
func _initialize():run.call_deferred()
func ticks(n:int):
	for i in n:await physics_frame;await process_frame
func run():
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission;pc=mission.player;gun=mission.firearm
	await ticks(25);gun.equip();await ticks(30)
	var rig:CameraRig=pc.get_node("CameraRig")
	for crouch in [false,true]:
		if crouch:Input.action_press("crouch")
		for pitch in [-1.2,-0.8,-0.45,-0.20,0.0,0.35,0.50,0.8,1.0]:
			rig.pitch=pitch;await ticks(35)
			var error:float=maxf(gun.pose.left_error,gun.pose.right_error)
			print("POSE|crouch=",crouch,"|pitch=",pitch,"|error=",error,"|clamp=",gun.pose.reach_error,"|stock_clearance=",gun.pose.stock_clearance,"|right=",gun.pose.right_error,"|left=",gun.pose.left_error)
			if error>0.01 or gun.pose.stock_clearance<0.079:failures+=1
	Input.action_release("crouch");rig.pitch=-0.10
	for move in ["move_forward","move_left","move_back","move_right"]:
		Input.action_press(move)
		var error:=0.0
		for i in 45:
			await ticks(1);error=maxf(error,maxf(gun.pose.left_error,gun.pose.right_error))
		Input.action_release(move);await ticks(20)
		print("MOTION|",move,"|error=",error)
		if error>0.01 or gun.pose.stock_clearance<0.079:failures+=1
	print("SUMMARY|pose matrix failures=",failures)
	quit(1 if failures else 0)
