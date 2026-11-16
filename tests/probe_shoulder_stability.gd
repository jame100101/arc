extends SceneTree
## Read-only instrumented live-input numerical regression probe.
## Run with --headless --fixed-fps 60. Passing coarse jump guards is not visual acceptance.
class Observer extends SkeletonModifier3D:
	var data:Dictionary={}
	func _process_modification():
		var sk:=get_skeleton();data={"incoming_bones":{}}
		for n in ["root", "pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "foot_l", "foot_r"]:
			var b:=sk.find_bone(n);var t:=sk.get_bone_global_pose(b);var q:=t.basis.orthonormalized().get_rotation_quaternion();var l:=sk.get_bone_pose_rotation(b)
			data["incoming_bones"][n]={"p":[t.origin.x,t.origin.y,t.origin.z],"q":[q.x,q.y,q.z,q.w],"lq":[l.x,l.y,l.z,l.w]}
		for n in ["foot_l","foot_r","pelvis","spine_01","spine_03"]:
			var b:=sk.find_bone(n);var t:=sk.get_bone_global_pose(b);var motion:=t.basis*sk.get_bone_global_rest(b).basis.inverse()
			data[n+"_z"]=t.origin.z;data[n+"_yaw"]=atan2(motion.z.x,motion.z.z);data[n+"_roll"]=atan2(motion.x.y,motion.y.y)
var pc:Node
var gun:Node
var am:Node
var obs:Observer
var label:=""
var rows:Array=[]
var segment:=""
var failures:=0
var passes:=0
const OUT:="res://verification/shoulder-stability-20261110/final-joints/"
func _initialize():run.call_deferred()
func tick(n:int):
	for i in n:await physics_frame;await process_frame
func snapshot():
	if label=="":return
	var r:=obs.data.duplicate();r["gait"]=label;r["segment"]=segment;r["frame"]=rows.size();r["gait_swing"]=am.firearm_body.gait_swing;r["carry"]=am.firearm_body.carry_motion
	var sk:Skeleton3D=am.skeleton
	for n in ["foot_l","foot_r","pelvis","spine_01","spine_03","upperarm_r","hand_r","hand_l"]:
		var b:=sk.find_bone(n);var t:Transform3D=am._final_pose[b];var motion:Basis=t.basis*sk.get_bone_global_rest(b).basis.inverse()
		r["final_"+n+"_x"]=t.origin.x;r["final_"+n+"_z"]=t.origin.z;r["final_"+n+"_yaw"]=atan2(motion.z.x,motion.z.z);r["final_"+n+"_roll"]=atan2(motion.x.y,motion.y.y)
	r["left_grip"]=gun.pose.left_error;r["right_grip"]=gun.pose.right_error;r["aim_blend"]=gun.pose.aim_blend;r["firing_level"]=gun.pose.firing_level;r["grip"]=maxf(gun.pose.right_error,gun.pose.left_error);r["reach"]=gun.pose.reach_error;r["finite"]=gun.pose.weapon.transform.is_finite();r["gun_y"]=gun.pose.weapon.position.y;r["shot_count"]=gun.shots_fired;r["speed"]=pc.velocity.length();r["gun_x"]=gun.pose.weapon.position.x;r["gun_z"]=gun.pose.weapon.position.z;r["gun_yaw"]=atan2(gun.pose.weapon.basis.z.x,gun.pose.weapon.basis.z.z);r["gait_offset_x"]=gun.pose.gait_offset.x
	r["body_debug"]=am.firearm_body.debug.duplicate(true);r["foot_ik_debug"]=am.foot_ik.debug.duplicate(true)
	r["final_bones"]={}
	for n in ["root", "pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r", "foot_l", "foot_r"]:
		var b:=sk.find_bone(n);var t:Transform3D=am._final_pose[b];var q:=t.basis.orthonormalized().get_rotation_quaternion();var l:=sk.get_bone_pose_rotation(b)
		r["final_bones"][n]={"p":[t.origin.x,t.origin.y,t.origin.z],"q":[q.x,q.y,q.z,q.w],"lq":[l.x,l.y,l.z,l.w]}
	r["gun_q"]=[gun.pose.weapon.quaternion.x,gun.pose.weapon.quaternion.y,gun.pose.weapon.quaternion.z,gun.pose.weapon.quaternion.w]
	rows.append(r)
func check(ok:bool, text:String):
	if ok:passes+=1
	else:failures+=1
	print(("NUMERIC_GUARD|" if ok else "GUARD_EXCEEDED|")+text)
func correlation(a:Array,b:Array)->float:
	var ax:=0.0;var bx:=0.0
	for i in a.size():ax+=float(a[i]);bx+=float(b[i])
	ax/=a.size();bx/=b.size()
	var ab:=0.0;var aa:=0.0;var bb:=0.0
	for i in a.size():
		var x:=float(a[i])-ax;var y:=float(b[i])-bx;ab+=x*y;aa+=x*x;bb+=y*y
	return ab/sqrt(maxf(aa*bb,0.000000000001))
func save_and_check(tag:String, skip:int):
	var f:=FileAccess.open(OUT+tag+".json",FileAccess.WRITE);f.store_string(JSON.stringify(rows));f.close()
	var max_grip:=0.0;var max_reach:=0.0;var valid:=true;var max_d2:=0.0;var max_angle:=0.0;var worst_frame:=0
	var lo:=99.0;var hi:=-99.0;var source:Array=[];var chest:Array=[]
	for i in range(skip,rows.size()):
		var r:Dictionary=rows[i];max_grip=maxf(max_grip,r.grip);max_reach=maxf(max_reach,r.reach);valid=valid and r.finite
		lo=minf(lo,r.gait_swing);hi=maxf(hi,r.gait_swing);source.append(r.spine_03_yaw);chest.append(r.final_spine_03_yaw)
		if i>=2:
			var p:=Vector3(r.gun_x,r.gun_y,r.gun_z);var b:Dictionary=rows[i-1];var c:Dictionary=rows[i-2]
			var d2:=(p-2.0*Vector3(b.gun_x,b.gun_y,b.gun_z)+Vector3(c.gun_x,c.gun_y,c.gun_z)).length()
			if d2>max_d2:max_d2=d2;worst_frame=i
			var q:Array=r.gun_q;var prev:Array=b.gun_q
			max_angle=maxf(max_angle,Quaternion(q[0],q[1],q[2],q[3]).angle_to(Quaternion(prev[0],prev[1],prev[2],prev[3])))
	check(valid,tag+" all weapon transforms finite")
	check(max_grip<0.001,tag+" both hands contact within 1mm")
	check(max_reach<0.001,tag+" arm reach clamp under 1mm")
	check(max_d2<0.065,tag+" no large local gun displacement discontinuity (65mm d2 guard)")
	check(max_angle<deg_to_rad(12.0),tag+" no large one-frame angular jump (12deg guard)")
	if tag!="transitions":
		check(lo<-.4 and hi>.4,tag+" stride signal is bidirectional")
		check(am.firearm_body.reference.ready,tag+" licensed authored rifle-run reference sampled from actual leg phase")
	print("METRIC|",tag,"|max_grip_m=",max_grip,"|max_reach_m=",max_reach,"|gun_max_d2_m=",max_d2,"|worst_frame=",worst_frame,"|worst_segment=",rows[worst_frame].segment,"|max_angle_deg=",rad_to_deg(max_angle),"|source_final_chest_corr=",correlation(source,chest))
func run():
	DirAccess.make_dir_recursive_absolute(OUT)

	var mission:Node=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission;pc=mission.player;gun=mission.firearm;am=pc.get_node("Model")
	await tick(30);gun.equip();await tick(30)
	obs=Observer.new();am.skeleton.add_child(obs);am.skeleton.move_child(obs,am.firearm_body.get_index());am.skeleton.skeleton_updated.connect(snapshot)
	for gait in ["walk","jog","sprint"]:
		Input.action_release("move_forward");Input.action_release("sprint");pc.teleport(Vector3(0,0.04,12),0.0);pc.walk_toggled=gait=="walk";pc.get_node("CameraRig").yaw=0.0;pc.get_node("CameraRig").pitch=0.0;await tick(40)
		rows=[];label=gait;segment=gait;Input.action_press("move_forward");if gait=="sprint":Input.action_press("sprint")
		await tick(120);label="";save_and_check(gait,32)
	Input.action_release("move_forward");Input.action_release("sprint");pc.teleport(Vector3(0,0.04,12),0.0);pc.walk_toggled=false;await tick(50)
	rows=[];label="transitions";segment="W";Input.action_press("move_forward");await tick(30)
	segment="W_Shift";Input.action_press("sprint");await tick(30)
	segment="W_releaseShift";Input.action_release("sprint");await tick(30)
	segment="D";Input.action_release("move_forward");Input.action_press("move_right");await tick(24)
	segment="A";Input.action_release("move_right");Input.action_press("move_left");await tick(24)
	segment="stop";Input.action_release("move_left");await tick(30)
	segment="hip_fire";Input.action_press("melee_attack");await tick(30);Input.action_release("melee_attack")
	segment="ADS";Input.action_press("aim");await tick(40);Input.action_release("aim")
	label="";save_and_check("transitions",0)
	check(gun.shots_fired>0,"transition input includes accepted hip-fire shots")
	am.skeleton.skeleton_updated.disconnect(snapshot)
	print("SUMMARY|",passes," passed|",failures," failed");mission.queue_free();await tick(3)
	# Allow stopped WAV playbacks to drain in fast fixed-fps headless teardown.
	OS.delay_msec(100);await tick(2);quit(1 if failures else 0)
