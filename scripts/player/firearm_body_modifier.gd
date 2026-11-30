extends SkeletonModifier3D
## Grounded weight transfer BEFORE FootIK. Only rifle states affect the body;
## camera, controller root, foot lengths and original traversal remain intact.
const RifleReference=preload("res://scripts/player/rifle_animation_reference.gd")
var reference=RifleReference.new()
var reference_sample:Dictionary={}
var reference_phase:=0.0
var reference_weight:=0.0
var reference_pose_weight:=1.0
var reference_offset:=0.0
var reference_configured:=false
var carry_frame_delta:=Basis.IDENTITY
var animator:Node
var weight:=0.0
var debug:Dictionary={}
var _bones:Dictionary={}
var gait_swing:=0.0
var carry_motion:=0.0
var gait_lift:=0.0
var crouch_rifle_weight:=0.0
var crouch_pose_weight:=0.0
var crouch_carry_weight:=0.0
var source_torso_preserve:=0.0
var source_chest_motion:=Basis.IDENTITY
func _bone(n:String) -> int:
	if not _bones.has(n):_bones[n]=get_skeleton().find_bone(n)
	return int(_bones[n])
func _basis(sk:Skeleton3D,b:int,basis:Basis) -> void:
	var p:=sk.get_bone_parent(b);var pb:=sk.get_bone_global_pose(p).basis if p>=0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(b,(pb.inverse()*basis).orthonormalized().get_rotation_quaternion())
static func response(age:float,delay:float,attack:float,decay:float) -> float:
	var t:=age-delay
	return 0.0 if t<0.0 else (1.0-exp(-t/attack))*exp(-t/decay)
func _process_modification() -> void:
	if not is_instance_valid(animator) or not is_instance_valid(animator.get("firearm_pose")):return
	var pose:Node=animator.firearm_pose;var sk:=get_skeleton()
	var active:bool=pose.equipped and pose.usable
	weight=move_toward(weight,1.0 if active else 0.0,get_process_delta_time()/0.20)
	if not active:
		weight=0.0
		crouch_rifle_weight=0.0
		crouch_pose_weight=0.0
		crouch_carry_weight=0.0
		debug={}
		return
	if pose.stowing:weight=1.0-smoothstep(0.76,pose.Stow.DURATION,pose.stow_time)
	var speed:float=animator.p_speed
	var dt:=minf(get_process_delta_time(),0.05)
	# Actual CC0 Running_HoldingRifle trajectory, sampled from the SAME
	# normalized leg phase. Periodic fitting removes source key/seam velocity
	# corners; no independent oscillation clock or unarmed arm-swing restore.
	if not reference_configured:
		reference_configured=true;reference.configure(sk)
	var handling:bool=pose.aiming or pose.fire_requested or pose.shot_age<0.45 or pose.reload_progress>=0.0
	var motion_target:=smoothstep(0.15,2.0,speed)*(0.10 if handling else 1.0)
	carry_motion=move_toward(carry_motion,motion_target,dt/0.24)
	var leg_length:float=animator.anim_tree.get("parameters/ground/walk_clip/current_length")
	var leg_position:float=animator.anim_tree.get("parameters/ground/walk_clip/current_position")
	var offset_target:float=lerpf(-0.061523,lerpf(0.083008,0.0625,animator.run_style),animator.gait)
	reference_offset=lerpf(reference_offset,offset_target,1.0-exp(-14.0*dt))
	reference_phase=fposmod(leg_position/maxf(leg_length,0.001)+reference_offset,1.0)
	reference_sample=reference.sample(reference_phase)
	# Crouch has an independent authored clock, so fade this standing-run
	# overlay out instead of driving it from a possibly stopped walk clock.
	reference_pose_weight=1.0-smoothstep(0.0,1.0,animator._crouch_s)
	# Ride the controller's existing crouch blend and keep the low gait's
	# pelvis/feet. Never use the standing-rifle cycle to pose a crouched walker.
	var crouch_target:=1.0 if pose._selected_shell_id == pose.FirearmItem.ID and animator._pc.is_crouched and animator._pc.is_on_floor() and not pose.stowing else 0.0
	crouch_rifle_weight=move_toward(crouch_rifle_weight,crouch_target,dt/0.20)
	crouch_pose_weight=smoothstep(0.0,1.0,crouch_rifle_weight)*smoothstep(0.0,1.0,animator._crouch_s)
	var hands_working:=smoothstep(0.0,1.0,pose.firing_level)
	var aim_weight:=maxf(hands_working,smoothstep(0.0,1.0,pose.aim_blend))
	var handling_weight:=0.0
	if pose.reload_progress>=0.0:
		handling_weight=smoothstep(0.0,0.12,pose.reload_progress)*(1.0-smoothstep(0.90,1.0,pose.reload_progress))
	crouch_carry_weight=crouch_pose_weight*(1.0-aim_weight)*(1.0-handling_weight)
	reference_weight=lerpf(0.34,0.48,smoothstep(1.8,6.8,speed))*smoothstep(0.1,0.95,carry_motion)*reference_pose_weight
	var authored:Vector3=reference_sample.get("spine_01_rotvec",Vector3.ZERO)
	gait_swing=clampf(authored.y/0.26,-1.0,1.0)
	gait_lift=(1.0-gait_swing*gait_swing)*carry_motion
	source_torso_preserve=0.0
	source_chest_motion=sk.get_bone_global_pose(_bone("spine_03")).basis*sk.get_bone_global_rest(_bone("spine_03")).basis.inverse()
	var planted:=1.0-smoothstep(0.2,1.4,speed)
	var shoulder:float=pose.recoil_gun
	var chest:float=pose.recoil_chest
	var hips:float=pose.recoil_hips
	var p:float=pose.reload_progress
	var reload:=smoothstep(0.0,0.12,p)*(1.0-smoothstep(0.90,1.0,p)) if p>=0 else 0.0
	var pocket:=sin(clampf((p-0.22)/0.52,0.0,1.0)*PI)*reload
	var seat:=exp(-pow((p-0.88)/0.025,2.0)) if p>=0 else 0.0
	var pelvis:=_bone("pelvis");var pp:=sk.get_bone_global_pose(pelvis)
	var shift:=Vector3(0.018*pocket,-0.020*planted-0.010*hips*planted-0.018*pocket*planted,0.013*planted-0.016*hips*planted)*weight
	var parent:=sk.get_bone_parent(pelvis)
	var parent_xf:=sk.get_bone_global_pose(parent) if parent>=0 else Transform3D.IDENTITY
	sk.set_bone_pose_position(pelvis,parent_xf.affine_inverse()*(pp.origin+shift))
	# Small pelvic rotation and knee compression are resolved against planted
	# feet by the following FootIK layer, not by dragging the controller root.
	_basis(sk,pelvis,Basis(Vector3.UP,(-0.025*pocket+0.012*hips)*weight)*pp.basis)
	var yaw:=-0.42+0.065*reload+0.060*pocket
	var lean:=0.10-0.055*chest+0.035*pocket+0.012*seat
	# Compact ADS leans into the shoulder pocket rather than chasing the gun.
	var compact_ads:=smoothstep(0.0,1.0,pose.aim_blend)*smoothstep(0.0,1.0,pose.ads_alignment_weight)
	if pose.stowing:compact_ads=pose.stow_compact_ads
	yaw+=0.22*compact_ads
	lean+=0.25*compact_ads
	# Less bladed, forward torso in the low stance. Reduce the extra lean
	# on ADS where the existing eye-to-sight solver already adds support.
	yaw+=crouch_pose_weight*lerpf(0.13,0.09,aim_weight)
	lean+=crouch_pose_weight*lerpf(0.19,0.10,aim_weight)
	var spine1:=_bone("spine_01")
	var root_motion:=sk.get_bone_global_pose(_bone("root")).basis*sk.get_bone_global_rest(_bone("root")).basis.inverse()
	var target:=root_motion*Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lean)*sk.get_bone_global_rest(spine1).basis
	target=target*Basis(Quaternion.IDENTITY.slerp(reference_sample.get("spine_01_delta",Quaternion.IDENTITY),reference_weight))
	_basis(sk,spine1,sk.get_bone_global_pose(spine1).basis.slerp(target,weight))
	for n in ["spine_02","spine_03"]:
		var b:=_bone(n);var q:=sk.get_bone_rest(b).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(b,sk.get_bone_pose_rotation(b).slerp(q*Quaternion.IDENTITY.slerp(reference_sample.get("spine_03_delta",Quaternion.IDENTITY),reference_weight) if n=="spine_03" else q,weight))
	var chest_motion:=sk.get_bone_global_pose(_bone("spine_03")).basis*sk.get_bone_global_rest(_bone("spine_03")).basis.inverse()
	carry_frame_delta=chest_motion*Basis.IDENTITY.slerp(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,lean),weight).inverse()
	var neck:=_bone("neck_01");var head:=_bone("Head")
	for b in [neck,head]:
		var base:=sk.get_bone_rest(b).basis.get_rotation_quaternion()
		var nod:=Quaternion(Vector3.RIGHT,(0.11*reload+0.065*pocket+0.012*shoulder)*weight)
		sk.set_bone_pose_rotation(b,sk.get_bone_pose_rotation(b).slerp(base*nod,weight))
	debug={"reference_ready":reference.ready,"reference_phase":reference_phase,"reference_offset":reference_offset,"reference_weight":reference_weight,"reference_pose_weight":reference_pose_weight,"source_torso_preserve":source_torso_preserve,"source_chest_motion":source_chest_motion.get_euler(),"gait_swing":gait_swing,"carry_motion":carry_motion,"gait_lift":gait_lift,"shoulder_response":shoulder,"chest_response":chest,"pelvis_response":hips,"pelvis_shift":shift,"reload_weight":reload,"pocket_weight":pocket,"seat_impulse":seat,"low_rifle":crouch_pose_weight,"low_carry":crouch_carry_weight,"torso_yaw":yaw,"torso_lean":lean}
