extends SceneTree
var mission:Node3D
var gun:Node3D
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
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	gun=mission.firearm;await ticks(30);gun.equip();await ticks(40)
	var low:Transform3D=gun.pose.weapon.transform
	check(gun.pose.aim_blend==0.0,"Low ready before aim")
	Input.action_press("aim");await ticks(5)
	check(gun.pose.aim_blend>0 and gun.pose.aim_blend<1,"Raise has intermediate frames")
	await ticks(40);var high:Transform3D=gun.pose.weapon.transform
	check(gun.pose.aim_blend>.99,"Aim settles")
	print("ADS|",gun.pose.debug_state())
	check(low.basis.z.angle_to(high.basis.z)>.20,"Visible rifle rotation exceeds 11 degrees")
	check((high*gun.pose.marker("Muzzle")).y-(low*gun.pose.marker("Muzzle")).y>.10,"Muzzle rises over 10cm")
	check(gun.pose.right_error<.02 and gun.pose.left_error<.02,"Both hands remain on rifle")
	var sk:Skeleton3D=gun.pose.get_skeleton()
	for i in 2:
		var p:Transform3D=gun.pose._pocket_pose(i)
		check(p.origin.x<.27,"Pouch %d close to support hip"%i)
	for strap in gun.pose.attachment_straps:check(strap.scale.y<.09,"Belt loop not horizontal outrigger")
	Input.action_release("aim");await ticks(40)
	check(gun.pose.aim_blend==0,"Release returns low ready")
	gun.unequip();await ticks(3);check(not gun.pose.weapon.visible,"Stow hides rifle")
	mission.queue_free();await ticks(3);print("RESULT|",passed,"|",failed);quit(1 if failed else 0)
