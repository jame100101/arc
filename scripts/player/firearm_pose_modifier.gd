extends SkeletonModifier3D
## Independent procedural rifle layer. Never translates or scales arm bones.
## Only active for the issued rifle; existing locomotion/pickup/melee are intact.
const Stow = preload("res://scripts/player/rifle_stow_motion.gd")
var stowing := false
var stow_time := 0.0
var back_stowed := false
var stow_start := Transform3D.IDENTITY
var _last_stow_chest := Transform3D.IDENTITY
var stow_compact_ads:=0.0
var stow_debug := {}
var stow_harness:Array[MeshInstance3D]=[]

const Visual = preload("res://scripts/game/firearm_visual.gd")
const Anatomy = preload("res://scripts/player/melee_grip_anatomy.gd")
var _support_grip_rest:=Vector3.ZERO
var animator: Node
var equipped := false
var usable := false
var reload_progress := -1.0
var recoil := 0.0
var shot_age := 10.0
var recoil_gun := 0.0
var recoil_chest := 0.0
var recoil_hips := 0.0
var precision_focus := 0.0
var spare_magazine: Node3D
var pocket_visuals: Array[Node3D]=[]
var spare_slot:=0
var magazine_handoffs:=0
var reload_stage:="ready"
var left_contact_object:="handguard"
var aim_pitch := 0.0
var aiming := false
var fire_requested:=false
var firing_level:=0.0
var sprinting:=false
var sprint_weight:=0.0
var reload_empty:=false
var _carry_clearance:=0.0
var _carry_pose_valid:=false
var _carry_pose:=Transform3D.IDENTITY
var gait_offset:=Vector3.ZERO
var gait_angles:=Vector3.ZERO
var _armed_skin_cache:Dictionary={}
var aim_blend := 0.0
var ads_alignment_weight:=0.0
var weapon: Node3D
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
var _alternate_shells: Dictionary = {}
var _selected_shell_id := FirearmItem.ID
var _rifle_shell_visibility: Dictionary = {}

func set_pulse_shell(enabled: bool) -> void:
	set_ranged_shell(FirearmItem.PULSE_ID if enabled else FirearmItem.ID)

func set_ranged_shell(id: String) -> void:
	if _selected_shell_id == id or not is_instance_valid(weapon):return
	if _selected_shell_id == FirearmItem.ID:
		for child in weapon.get_children():
			if child is Node3D and not child is Marker3D and not child in _alternate_shells.values():
				_rifle_shell_visibility[child]=child.visible
				child.hide()
	elif _alternate_shells.has(_selected_shell_id):
		_alternate_shells[_selected_shell_id].hide()
	if id == FirearmItem.ID:
		for child in _rifle_shell_visibility:
			if is_instance_valid(child):child.visible=_rifle_shell_visibility[child]
		_rifle_shell_visibility.clear()
	else:
		if not _alternate_shells.has(id):
			var shell:Node3D=preload("res://scripts/game/prism_fan_visual.gd").build() if id==FirearmItem.PRISM_ID else preload("res://scripts/game/pulse_projector_visual.gd").build()
			_alternate_shells[id]=shell
			weapon.add_child(shell)
		_alternate_shells[id].show()
	_selected_shell_id=id
var flash: Node3D
var flash_time := 0.0
var magazine: Node3D
var magazine_rest := Transform3D.IDENTITY
var right_error := 0.0
var left_error := 0.0
var reach_error := 0.0
var pose_ready := false
var _blend := 0.0
var _bones := {}
var right_contact := Vector3.ZERO
var left_contact := Vector3.ZERO
var muzzle_world := Vector3.ZERO
var shoulder_world := Vector3.ZERO
var stock_clearance := 0.0
var muzzle_direction := Vector3.FORWARD
var _flash_serial := 0
var _torso_skin: Array[Dictionary]=[]
var _torso_points:=PackedVector3Array()
var skin_front_clearance:=0.0
var _stock_points:=PackedVector3Array()
var _skin_bins:Dictionary={}
var _skin_profiles:Dictionary={}
var _skin_vertex_bins:Dictionary={}
var _skin_faces:Array[Vector3i]=[]
var attachment_straps:Array[MeshInstance3D]=[]
var belt_segments:Array[MeshInstance3D]=[]
# Mesh-measured eye landmark and the open procedural optic aperture.
# The original solid rear block remains unchanged under the raised optic.
const RIGHT_EYE_LOCAL:=Vector3(-0.03377604,0.10114326,0.08039738)
const SIGHT_REAR:=Vector3(0,0.218,-0.025)
const SIGHT_FRONT:=Vector3(0,0.218,0.105)
var eye_line_error:=0.0
var eye_relief:=0.0
var head_rest_error:=0.0
var gaze_error:=0.0
var eye_world:=Vector3.ZERO
var sight_world:=Vector3.ZERO


func _ready() -> void:
	var sk:=get_skeleton()
	weapon=Visual.build();sk.add_child(weapon);weapon.visible=false
	_support_grip_rest=(weapon.get_node("LeftGrip") as Node3D).position
	magazine=weapon.get_node_or_null("Magazine")
	if magazine:
		magazine_rest=magazine.transform
		spare_magazine=magazine.duplicate() as Node3D;spare_magazine.name="RifleReserveMagazine";sk.add_child(spare_magazine)
	_build_pockets(sk)
	_build_stow_harness(sk)
	_cache_torso_skin(sk)
	_cache_stock_points()
	flash=Node3D.new();flash.name="MuzzleFlash";weapon.get_node("Muzzle").add_child(flash)
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(1.0,0.72,0.23);mat.emission_enabled=true;mat.emission=Color(1.0,0.45,0.05);mat.emission_energy_multiplier=2.0
	# Three pointed cross planes and a pale core cone: a short flame burst,
	# never a glowing projectile or an emissive overlay on the rifle itself.
	mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var points:=[Vector3(0,0,0),Vector3(-0.034,0,0.035),Vector3(-0.011,0,0.075),Vector3(0,0,0.155),Vector3(0.014,0,0.074),Vector3(0.036,0,0.035)]
	var vertices:=PackedVector3Array();var colors:=PackedColorArray()
	for i in range(1,5):
		for j in [0,i,i+1]:
			vertices.append(points[j]);colors.append(Color(1.0,0.93,0.5) if j==0 else Color(1.0,0.45 if j!=3 else 0.72,0.08))
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_COLOR]=colors
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for i in 3:
		var burst:=MeshInstance3D.new();burst.mesh=mesh;burst.material_override=mat;burst.rotation.z=float(i)*PI/3.0;flash.add_child(burst)
	var core:=MeshInstance3D.new();var cone:=CylinderMesh.new();cone.top_radius=0.0;cone.bottom_radius=0.018;cone.height=0.09;cone.radial_segments=6
	var core_mat:=StandardMaterial3D.new();core_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;core_mat.albedo_color=Color(1.0,0.98,0.78)
	core.mesh=cone;core.material_override=core_mat;core.rotation.x=PI/2;core.position.z=0.045;flash.add_child(core)
	flash.visible=false
	# Pickup modifies the chest after this modifier. Resolve passive equipment
	# against the final skeleton, never the pre-pickup intermediate pose.
	sk.skeleton_updated.connect(_sync_stowed_final_pose)

func _sync_stowed_final_pose() -> void:
	if not is_inside_tree():return
	if not back_stowed or equipped or stowing or not is_instance_valid(weapon):return
	var sk:=get_skeleton()
	if not is_instance_valid(sk) or not sk.is_inside_tree() or not weapon.is_inside_tree():return
	weapon.transform=_stow_chest(sk)*Stow.dock()
	_update_stow_harness(sk)

func _bone(n:String) -> int:
	if not _bones.has(n):_bones[n]=get_skeleton().find_bone(n)
	return int(_bones[n])

func pulse() -> void:
	flash_time=0.045;_flash_serial+=1
	flash.rotation.z=float(_flash_serial%3)*0.52

func clear_transients() -> void:
	flash_time=0.0;recoil=0.0;shot_age=10.0;firing_level=0.0;ads_alignment_weight=0.0;fire_requested=false;_carry_clearance=0.0;_carry_pose_valid=false;recoil_gun=0.0;recoil_chest=0.0;recoil_hips=0.0;reload_progress=-1.0;reload_stage="ready";left_contact_object="handguard"
	if is_instance_valid(flash):flash.visible=false
	if is_instance_valid(magazine):magazine.transform=magazine_rest;magazine.visible=_selected_shell_id==FirearmItem.ID
	if is_instance_valid(spare_magazine):spare_magazine.transform=_pocket_pose(spare_slot);spare_magazine.visible=equipped and _selected_shell_id==FirearmItem.ID

func _build_pockets(sk:Skeleton3D) -> void:
	var material:=StandardMaterial3D.new();material.albedo_color=Color("4a5147");material.roughness=0.95
	for slot in 2:
		var pocket:=Node3D.new();pocket.name="RifleMagazinePocket%d"%slot;sk.add_child(pocket);pocket_visuals.append(pocket)
		# Open-top fabric cup, not a solid box containing an invisible prop.
		for part in [[Vector3(0,-0.10,0),Vector3(0.082,0.008,0.105)],[Vector3(-0.039,-0.052,0),Vector3(0.006,0.10,0.105)],[Vector3(0.039,-0.052,0),Vector3(0.006,0.10,0.105)],[Vector3(0,-0.052,-0.050),Vector3(0.078,0.10,0.006)],[Vector3(0,-0.052,0.050),Vector3(0.078,0.10,0.006)]]:
			var mesh:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=part[1];mesh.mesh=box;mesh.position=part[0];mesh.material_override=material;pocket.add_child(mesh)

	# Reusable rigid ribbons connect the outward pouches to a hip suspension
	# point. No per-frame mesh rebuilding or whole-body cloth simulation.
	for i in 4:
		var strap:=MeshInstance3D.new();strap.name="RifleSuspensionStrap%d"%i
		var box:=BoxMesh.new();box.size=Vector3.ONE;strap.mesh=box;strap.material_override=material;sk.add_child(strap);attachment_straps.append(strap)

	# Visible waist belt anchors the pouches; created once, pelvis-bound.
	for i in 24:
		var segment:=MeshInstance3D.new();segment.name="RifleBelt%d"%i
		var box:=BoxMesh.new();box.size=Vector3.ONE
		segment.mesh=box;segment.material_override=material;sk.add_child(segment);belt_segments.append(segment)

func _pocket_pose(slot:int) -> Transform3D:
	var sk:=get_skeleton();var pelvis:=_bone("pelvis")
	var motion:=sk.get_bone_global_pose(pelvis)*sk.get_bone_global_rest(pelvis).affine_inverse()
	return motion*Transform3D(Basis(Vector3.UP,0.12),Vector3(0.190,1.14,0.065 if slot==0 else -0.055))

func _strap_segment(node:MeshInstance3D,a:Vector3,b:Vector3) -> void:
	var direction:=(b-a).normalized();var side:=direction.cross(Vector3.FORWARD).normalized()
	if side.length_squared()<0.1:side=direction.cross(Vector3.RIGHT).normalized()
	node.transform=Transform3D(Basis(side,direction,side.cross(direction)),(a+b)*0.5)
	node.scale=Vector3(0.028,a.distance_to(b),0.004)

func _mechanical_harness() -> bool:
	return preload("res://scripts/player/appearance_catalog.gd").mechanical()

func _update_pockets() -> void:
	var sk:=get_skeleton();var pelvis_bone:=_bone("pelvis")
	var motion:=sk.get_bone_global_pose(pelvis_bone)*sk.get_bone_global_rest(pelvis_bone).affine_inverse()
	var mechanical:=_mechanical_harness()
	var rx:=0.14 if mechanical else 0.155
	var rz:=0.07 if mechanical else 0.115
	var height:=1.015 if mechanical else 1.125
	for i in belt_segments.size():
		var a:=TAU*float(i)/24.0;var b:=TAU*float(i+1)/24.0
		var start:=Vector3(cos(a)*rx,height,sin(a)*rz)
		var end:=Vector3(cos(b)*rx,height,sin(b)*rz)
		var tangent:=(end-start).normalized()
		belt_segments[i].visible=equipped
		belt_segments[i].transform=motion*Transform3D(Basis(tangent,Vector3.UP,tangent.cross(Vector3.UP)),(start+end)*0.5)
		belt_segments[i].scale=Vector3(start.distance_to(end)+0.002,0.022 if mechanical else 0.045,0.008)
	for i in pocket_visuals.size():
		var pocket:=_pocket_pose(i);pocket_visuals[i].visible=equipped and _selected_shell_id==FirearmItem.ID;pocket_visuals[i].transform=pocket
		# Short belt loops remain in the pouch's pelvis-local frame, not a
		# world-axis outrigger that floats away when the hips turn.
		for j in 2:
			attachment_straps[i*2+j].visible=equipped
			var z:=(-0.030 if j==0 else 0.030)
			var b:=pocket*Vector3(-0.038,-0.035,z)
			var local_end:=motion.affine_inverse()*b
			var belt_z:=clampf(local_end.z,-rz*0.91,rz*0.91)
			var belt_x:=rx*sqrt(maxf(0.0,1.0-pow(belt_z/rz,2.0)))
			var a:=motion*Vector3(belt_x,height,belt_z)
			_strap_segment(attachment_straps[i*2+j],a,b)
			if mechanical:attachment_straps[i*2+j].scale.x=0.016

func finish_reload() -> void:
	# Swap the identities of two continuously visible original mesh objects.
	# The old mag stays in its pocket; the reserve becomes the installed mag.
	if not is_instance_valid(magazine) or not is_instance_valid(spare_magazine):return
	var old:=magazine;var replacement:=spare_magazine
	old.reparent(get_skeleton(),false)
	replacement.reparent(weapon,false);replacement.name="Magazine"
	old.name="RifleReserveMagazine"
	magazine=replacement;spare_magazine=old;spare_slot=1-spare_slot
	magazine.transform=magazine_rest;spare_magazine.transform=_pocket_pose(spare_slot)
	magazine_handoffs+=1

func marker(n:String) -> Vector3:
	return (weapon.get_node(n) as Node3D).position

func _process_modification() -> void:
	if not is_instance_valid(weapon):return
	var sk:=get_skeleton();var dt:=minf(get_process_delta_time(),0.05)
	_last_stow_chest=_stow_chest(sk)
	flash_time=maxf(0.0,flash_time-dt)
	weapon.visible=equipped or stowing or back_stowed
	_update_pockets()
	_update_stow_harness(sk)
	if is_instance_valid(spare_magazine):spare_magazine.visible=equipped and _selected_shell_id==FirearmItem.ID
	flash.visible=_selected_shell_id==FirearmItem.ID and equipped and usable and flash_time>0.0
	pose_ready=false
	if stowing:
		_apply_stow(sk)
		return
	if back_stowed and not equipped:
		weapon.transform=_stow_chest(sk)*Stow.dock()
	if not equipped:_blend=0.0;aim_blend=0.0;ads_alignment_weight=0.0;firing_level=0.0;sprint_weight=0.0;return
	if not usable:
		# Traversal owns both hands. Carry rifle on back, with no arm override.
		var chest_bone:=_bone("spine_03")
		var motion:=sk.get_bone_global_pose(chest_bone)*sk.get_bone_global_rest(chest_bone).affine_inverse()
		weapon.transform=motion*Transform3D(Basis(Vector3.FORWARD,0.18)*Basis(Vector3.RIGHT,-PI/2),Vector3(0,1.08,-0.22))
		clear_transients();_blend=0.0;aim_blend=0.0;return
	_blend=move_toward(_blend,1.0,dt/0.20)
	# Visible acquisition: low-ready to shoulder, reversible without snapping.
	sprint_weight=move_toward(sprint_weight,1.0 if sprinting else 0.0,dt/0.18)
	var want_level:bool=(fire_requested or shot_age<0.40) and reload_progress<0.0
	firing_level=move_toward(firing_level,1.0 if want_level else 0.0,dt/(0.22 if want_level else 0.34))
	var target_raise:=1.0 if aiming else (0.48 if want_level else 0.0)
	if reload_progress>=0.0:target_raise=0.0
	aim_blend=move_toward(aim_blend,target_raise,dt/(0.36 if target_raise>aim_blend else 0.48))
	# Hip raising and eye alignment are separate transitions. A hip pose is
	# already partly raised; toggling ADS must not instantly apply that amount
	# of eye/shoulder correction in one frame.
	ads_alignment_weight=move_toward(ads_alignment_weight,1.0 if aiming and reload_progress<0.0 else 0.0,dt/0.24)
	var raised:=smoothstep(0.0,1.0,aim_blend)
	var compact_ads:=raised*smoothstep(0.0,1.0,ads_alignment_weight)
	(weapon.get_node("LeftGrip") as Node3D).position=_support_grip_rest+Vector3(0,0,0.018*compact_ads)
	var rest_arms:={}
	for side in ["l","r"]:
		for n in ["clavicle_","upperarm_","lowerarm_","hand_"]:
			var b:=_bone(n+side);rest_arms[b]=sk.get_bone_pose_rotation(b)
	# Torso/hips are authored by FirearmBody before foot placement. Preserve
	# that force chain here; only the contacting shoulders/arms are solved.
	for side in ["l","r"]:
		var c:=_bone("clavicle_"+side);sk.set_bone_pose_rotation(c,sk.get_bone_rest(c).basis.get_rotation_quaternion())
	var chest:=_bone("spine_03")
	var chest_motion:=sk.get_bone_global_pose(chest)*sk.get_bone_global_rest(chest).affine_inverse()
	var reload_weight:=0.0
	if reload_progress>=0.0:reload_weight=smoothstep(0.0,0.18,reload_progress)*(1.0-smoothstep(0.82,1.0,reload_progress))
	var kick:=recoil_gun
	var supported:=smoothstep(0.0,1.0,precision_focus)
	var body_layer:Node=animator.firearm_body
	var carry:float=body_layer.carry_motion
	# Supported carry: both hands and the rigid rifle move together. Small
	# counter-swing in the forearms, not independent flailing or weapon shake.
	var locomotion_weight:=carry*(1.0-smoothstep(0.0,1.0,firing_level))*(1.0-raised)
	if reload_progress>=0.0:locomotion_weight=0.0
	var left_ref:Vector3=body_layer.reference_sample.get("elbow_l_delta_chest",Vector3.ZERO)
	var right_ref:Vector3=body_layer.reference_sample.get("elbow_r_delta_chest",Vector3.ZERO)
	gait_offset=sk.get_bone_global_pose(chest).basis*(left_ref+right_ref)*0.06*locomotion_weight*body_layer.reference_pose_weight
	gait_angles=Vector3.ZERO # Chest and authored elbow trajectory already supply coordinated motion.
	var low_carry:float=body_layer.crouch_carry_weight
	# Bring the low-ready muzzle up from the bent knees without changing
	# hipfire/ADS bore alignment or the rigid hand contacts.
	var handling_pitch:=-aim_pitch-0.10*low_carry+(0.24*(1.0-raised)+0.06*sprint_weight)*(1.0-smoothstep(0.0,1.0,firing_level))
	if reload_progress>=0.0:
		# Present the magwell to the support hand instead of inheriting a steep
		# downward carry angle. Keep this work pose until the hand is returning.
		var work_weight:=smoothstep(0.0,0.10,reload_progress)*(1.0-smoothstep(0.95,1.0,reload_progress))
		handling_pitch=lerpf(handling_pitch,0.12,work_weight)
	var rifle_basis:=Basis(Vector3.RIGHT,handling_pitch-kick*lerpf(0.044,0.024,supported))
	# A two-handed carry follows the actual final torso, so the rifle and
	# both hand contacts counter-swing with the same authored leg cycle.
	# Hip fire/ADS blend out this carry frame before the barrel alignment gate.
	rifle_basis=Basis.IDENTITY.slerp(body_layer.carry_frame_delta.orthonormalized(),0.85*locomotion_weight)*Basis(Vector3.UP,0.18*locomotion_weight)*rifle_basis
	# Inward cant seats the lower stock outside the pectoral surface.
	rifle_basis=rifle_basis*Basis(Vector3.BACK,-0.40*compact_ads)
	rifle_basis=rifle_basis*Basis.from_euler(gait_angles)
	rifle_basis=rifle_basis*Basis(Vector3.FORWARD,-0.16*reload_weight)*Basis(Vector3.UP,0.12*reload_weight)*Basis(Vector3.RIGHT,0.08*reload_weight)
	var origin:=Vector3(-0.18,1.34,0.18)+Vector3(0,-0.045*reload_weight,-0.027*recoil)
	# Protract the support shoulder through its clavicle rotation, not by
	# lengthening either arm. Keep barrel aim independent of idle chest lean.
	var clavicle:=_bone("clavicle_l")
	var clavicle_pose:=sk.get_bone_global_pose(clavicle)
	var shoulder:=sk.get_bone_global_pose(_bone("upperarm_l")).origin
	var arm_axis:=shoulder-clavicle_pose.origin
	# Scapular reach follows the work: protract at the fore-end, relax back
	# while the left hand visits the hip. The clavicle rotates at fixed length.
	var pocket_weight:=sin(clampf((reload_progress-0.22)/0.52,0.0,1.0)*PI) if reload_progress>=0.0 else 0.0
	var protraction:=lerpf(lerpf(0.18,0.28,raised),0.13,pocket_weight)+0.10*locomotion_weight+0.12*compact_ads
	_set_basis(sk,clavicle,Basis(Quaternion(arm_axis.normalized(),(arm_axis+Vector3(-0.015,-0.005,protraction)).normalized()))*clavicle_pose.basis)
	# Lift the firing shoulder into the butt pocket through the clavicle,
	# keeping its length and the entire arm chain unchanged.
	var firing_clavicle:=_bone("clavicle_r")
	var firing_pose:=sk.get_bone_global_pose(firing_clavicle)
	_set_basis(sk,firing_clavicle,Basis(Vector3.BACK,-0.32*raised*(1.0-reload_weight))*firing_pose.basis)
	var right_shoulder:=sk.get_bone_global_pose(_bone("upperarm_r")).origin
	origin=right_shoulder-rifle_basis*marker("StockContact")+Vector3(lerpf(-0.025,0.055,raised),lerpf(-0.115,0.025,raised),lerpf(0.125,0.06,raised))+Vector3(0,-0.018*reload_weight,-lerpf(0.016,0.006,supported)*kick)
	# Seat outboard, preserving rigid reach and actual skin constraints.
	origin+=Vector3(-0.115,0,0)*compact_ads
	origin+=gait_offset+Vector3(0.0,0.030,0.016)*low_carry
	weapon.transform=Transform3D(rifle_basis,origin)
	# The torso already carries the authoritative gait phase. Do not low-pass
	# the entire gun in skeleton space again: that delayed the hands 6–7 frames
	# behind the feet. Smooth state weights, then solve both rigid contacts.
	_sample_torso_skin(sk)
	var prefit_z:=weapon.position.z
	_fit_rigid_grips(sk)
	# Skin silhouette constraints can cease abruptly even with a smooth gait.
	# Retain only the retiring FORWARD clearance, never smooth/delay the whole
	# rifle or its hand contacts. New collision clearance always wins at once.
	var required_clearance:=maxf(0.0,weapon.position.z-prefit_z)
	_carry_clearance=maxf(required_clearance,lerpf(_carry_clearance,required_clearance+0.012,1.0-exp(-dt*14.0)))
	var clearance_weight:=(1.0-smoothstep(0.55,0.99,aim_blend))*(1.0-reload_weight)
	weapon.position.z+=maxf(0.0,_carry_clearance-required_clearance)*clearance_weight
	_fit_rigid_grips(sk)
	var sight_weight:=raised*smoothstep(0.0,1.0,ads_alignment_weight)*(1.0-reload_weight)
	# A shot briefly breaks perfect eye/sight lock; do not move the head
	# rigidly with every muzzle kick. The aimed posture recovers with the spring.
	sight_weight*=1.0-clampf(kick*0.12,0.0,0.15)
	# All iterative fits use one incoming neck/head pose. Reusing each fitted
	# result would compound the weight and silently erase recoil attenuation.
	var neck_baseline:=sk.get_bone_global_pose(_bone("neck_01")).basis
	var head_baseline:=sk.get_bone_pose_rotation(_bone("Head"))
	# Small rigid shoulder seating correction brings the sights to the eye,
	# rather than craning the face away from the sight direction.
	# The deeper torso lean gets one extra bounded eye-fit pass. Blend
	# its translation with the crouch so ADS cannot snap during stance changes.
	var low_sight:float=body_layer.crouch_pose_weight
	for i in (3 if low_sight>0.0001 else 2) if sight_weight>0.0001 else 0:
		_align_eye_to_sight(sk,sight_weight,neck_baseline,head_baseline)
		var eye_local:=sk.global_transform.affine_inverse()*eye_world
		var rear:=weapon.transform*SIGHT_REAR
		var sight_direction:=(weapon.transform*SIGHT_FRONT-rear).normalized()
		weapon.position+=(eye_local-rear).slide(sight_direction).limit_length(0.035)*sight_weight*(low_sight if i==2 else 1.0)
		_fit_rigid_grips(sk)
	_align_eye_to_sight(sk,sight_weight,neck_baseline,head_baseline)
	var rb:=_hand_basis(sk,"r",weapon.basis,false)
	var lb:=_hand_basis(sk,"l",weapon.basis,false)
	var right:=weapon.transform*marker("RightGrip")
	var left:=weapon.transform*marker("LeftGrip")
	var mag_grip:=weapon.transform*marker("MagazineGrip")
	var magazine_basis:=_hand_basis(sk,"l",weapon.basis,true)
	if magazine:magazine.transform=magazine_rest;magazine.visible=_selected_shell_id==FirearmItem.ID
	if spare_magazine:spare_magazine.transform=_pocket_pose(spare_slot);spare_magazine.visible=_selected_shell_id==FirearmItem.ID
	reload_stage="ready";left_contact_object="handguard"
	_update_weapon_action()
	if reload_progress>=0:
		var p:=reload_progress
		var seated:=weapon.transform*magazine_rest
		var removed:=seated;removed.origin+=weapon.basis*Vector3(0.090,-0.13,-0.060)
		var empty_pocket:=_pocket_pose(1-spare_slot)
		var reserve_pocket:=_pocket_pose(spare_slot)
		var old_pose:=seated;var new_pose:=reserve_pocket
		var grip_pose:=seated
		if p<0.13:
			var t:=smoothstep(0.0,0.13,p);left=left.lerp(mag_grip,t);lb=lb.slerp(magazine_basis,t)
			reload_stage="acquire_old";left_contact_object="transition"
		elif p<0.26:
			old_pose=seated.interpolate_with(removed,smoothstep(0.13,0.26,p));grip_pose=old_pose
			reload_stage="remove_old";left_contact_object="old_magazine"
		elif p<0.45:
			var t:=smoothstep(0.26,0.45,p);old_pose=removed.interpolate_with(empty_pocket,t);old_pose.origin+=Vector3(0.12,0.035,0.075)*sin(t*PI);grip_pose=old_pose
			reload_stage="retain_old";left_contact_object="old_magazine"
		elif p<0.54:
			old_pose=empty_pocket;var t:=smoothstep(0.45,0.54,p)
			grip_pose=empty_pocket.interpolate_with(reserve_pocket,t);grip_pose.origin+=Vector3(0.035,0.035,0)*sin(t*PI)
			reload_stage="change_grasp";left_contact_object="transition"
		elif p<0.77:
			old_pose=empty_pocket;var t:=smoothstep(0.54,0.77,p)
			new_pose=reserve_pocket.interpolate_with(removed,t);new_pose.origin+=Vector3(0.075,0.045,0.03)*sin(t*PI);grip_pose=new_pose
			reload_stage="lift_reserve";left_contact_object="reserve_magazine"
		elif p<0.90:
			old_pose=empty_pocket;new_pose=removed.interpolate_with(seated,smoothstep(0.77,0.90,p));grip_pose=new_pose
			reload_stage="insert_reserve";left_contact_object="reserve_magazine"
		else:
			old_pose=empty_pocket;new_pose=seated;var t:=smoothstep(0.91,1.0,p)
			if reload_empty:
				var release_point:=weapon.transform*marker("BoltRelease")
				if p<0.94:
					left=mag_grip.lerp(release_point,smoothstep(0.90,0.94,p));lb=magazine_basis
				else:
					left=release_point.lerp(left,smoothstep(0.95,1.0,p));lb=magazine_basis.slerp(lb,smoothstep(0.95,1.0,p))
			else:left=mag_grip.lerp(left,t);lb=magazine_basis.slerp(lb,t)
			reload_stage="release_bolt" if reload_empty and p<0.95 else "return_support";left_contact_object="bolt_release" if reload_empty and p>=0.94 and p<0.95 else "transition"
		magazine.transform=weapon.transform.affine_inverse()*old_pose
		spare_magazine.transform=new_pose
		if p>=0.13 and p<0.90:
			left=grip_pose.origin
			lb=_hand_basis(sk,"l",grip_pose.basis,true)
	# During the free return from a tactical reload, hand orientation changes
	# the wrist offset. Route that free hand inside its reachable sphere;
	# never move a held magazine, bolt contact, rifle grip, or stretch a bone.
	if reload_stage=="return_support" and left_contact_object=="transition":
		var shoulder_left:=sk.get_bone_global_pose(_bone("upperarm_l")).origin
		var hand_offset:=lb*Anatomy.grip_local(sk,"l",0.024)
		var wrist_delta:=left-hand_offset-shoulder_left
		var reach_limit:=sk.get_bone_rest(_bone("lowerarm_l")).origin.length()+sk.get_bone_rest(_bone("hand_l")).origin.length()-0.020
		left=shoulder_left+wrist_delta.limit_length(reach_limit)+hand_offset
	reach_error=0.0
	right_error=_grip(sk,"r",right,rb,chest_motion)
	left_error=_grip(sk,"l",left,lb,chest_motion)
	right_contact=right;left_contact=left
	# Blend all arm rotations on initial acquisition, not wrist alone.
	if _blend<1.0:
		for b in rest_arms:sk.set_bone_pose_rotation(b,(rest_arms[b] as Quaternion).slerp(sk.get_bone_pose_rotation(b),smoothstep(0,1,_blend)))
	stock_clearance=(weapon.transform*marker("StockContact")-sk.get_bone_global_pose(_bone("upperarm_r")).origin).z
	shoulder_world=sk.global_transform*sk.get_bone_global_pose(_bone("upperarm_r")).origin
	muzzle_world=sk.global_transform*weapon.transform*marker("Muzzle")
	muzzle_direction=(sk.global_basis*weapon.basis.z).normalized()
	pose_ready=_blend>=0.999 and right_error<0.02 and left_error<0.02
	_carry_pose=weapon.transform;_carry_pose_valid=true
	var chest_inverse:=sk.get_bone_global_pose(_bone("spine_03")).affine_inverse()
	for side in ["l","r"]:
		for part in ["upperarm_","lowerarm_","hand_"]:
			var b:=_bone(part+side);_armed_skin_cache[b]=chest_inverse*sk.get_bone_global_pose(b)

func _eye_cost(basis:Basis,pivot:Vector3,offset:Vector3,gaze_local:Vector3,rear:Vector3,direction:Vector3) -> float:
	var eye:=pivot+basis*offset
	var perpendicular:=(eye-rear).slide(direction).length_squared()
	var gaze:=(basis*gaze_local).normalized().dot(direction)
	return perpendicular+0.005*(1.0-gaze)

func _align_eye_to_sight(sk:Skeleton3D,weight:float,neck_baseline:Basis,head_baseline:Quaternion) -> void:
	var neck:=_bone("neck_01");var head:=_bone("Head")
	var np:=sk.get_bone_global_pose(neck)
	var head_rest:=sk.get_bone_rest(head)
	# Keep the entire head rigid relative to the neck. Independent opposing
	# neck/head turns shear the facial vertices shared by both skin groups.
	var offset:=head_rest*RIGHT_EYE_LOCAL
	var rear:=weapon.transform*SIGHT_REAR
	var direction:=(weapon.transform*SIGHT_FRONT-rear).normalized()
	var lateral:=Vector3.UP.cross(direction).normalized()
	var sight_frame:=Basis(lateral,direction.cross(lateral),direction)
	var base:=sight_frame*head_rest.basis.inverse()
	var best:=base
	var cost:=INF
	# Look along the actual crest line first, then roll the common neck/head
	# chain toward the stock. This preserves gaze rather than solving only
	# the eye point while the face still looks diagonally away.
	for i in range(-26,27):
		var candidate:=Basis(direction,float(i)*0.025)*base
		var trial:=_eye_cost(candidate,np.origin,offset,head_rest.basis.z,rear,direction)
		if trial<cost:cost=trial;best=candidate
	_set_basis(sk,neck,neck_baseline.slerp(best,weight))
	sk.set_bone_pose_rotation(head,head_baseline.slerp(head_rest.basis.get_rotation_quaternion(),weight))
	var eye:=sk.get_bone_global_pose(head)*RIGHT_EYE_LOCAL
	head_rest_error=sk.get_bone_pose_rotation(head).angle_to(head_rest.basis.get_rotation_quaternion())
	gaze_error=sk.get_bone_global_pose(head).basis.z.normalized().angle_to(direction)
	eye_line_error=(eye-rear).slide(direction).length()
	eye_relief=(rear-eye).dot(direction)
	eye_world=sk.global_transform*eye;sight_world=sk.global_transform*rear

func _cache_torso_skin(sk:Skeleton3D) -> void:
	# Exact linear-blend skin inputs from the installed mannequin mesh. This
	# runtime envelope prevents gross torso embedding; the independent audit
	# checks all actual triangles, including upperarms and detached magazines.
	for node in sk.find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		if mesh.skin==null:continue
		for surface in mesh.mesh.get_surface_count():
			var arrays:=mesh.mesh.surface_get_arrays(surface)
			var count:int=arrays[Mesh.ARRAY_BONES].size()/arrays[Mesh.ARRAY_VERTEX].size()
			var mapped:Dictionary={}
			for i in arrays[Mesh.ARRAY_VERTEX].size():
				var entries:Array=[];var torso_weight:=0.0
				for j in count:
					var w:float=arrays[Mesh.ARRAY_WEIGHTS][i*count+j]
					if w<=0:continue
					var bind:int=arrays[Mesh.ARRAY_BONES][i*count+j]
					var bone:=mesh.skin.get_bind_bone(bind)
					if mesh.skin.get_bind_name(bind)!=&"":bone=sk.find_bone(mesh.skin.get_bind_name(bind))
					var name:=sk.get_bone_name(bone)
					if name.begins_with("spine") or name.begins_with("clavicle") or name=="pelvis" or name.begins_with("upperarm"):torso_weight+=w
					entries.append({"bone":bone,"weight":w,"local":mesh.skin.get_bind_pose(bind)*(arrays[Mesh.ARRAY_VERTEX][i] as Vector3)})
				if torso_weight>0.5:
					var rest:=Vector3.ZERO
					for e in entries:rest+=(sk.get_bone_global_rest(e.bone)*(e.local as Vector3))*float(e.weight)
					if rest.y>1.05 and rest.y<1.70:
						mapped[i]=_torso_skin.size();_torso_skin.append({"weights":entries})
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			for j in range(0,indices.size(),3):
				if mapped.has(indices[j]) and mapped.has(indices[j+1]) and mapped.has(indices[j+2]):
					_skin_faces.append(Vector3i(mapped[indices[j]],mapped[indices[j+1]],mapped[indices[j+2]]))

func _sample_torso_skin(sk:Skeleton3D) -> void:
	_torso_points.clear();_skin_bins.clear();_skin_vertex_bins.clear();_skin_profiles.clear()
	var bones:Dictionary={}
	for entry in _torso_skin:
		var p:=Vector3.ZERO
		for w in entry.weights:
			if not bones.has(w.bone):
				var bone_name:=sk.get_bone_name(w.bone)
				if _armed_skin_cache.has(w.bone) and (bone_name.begins_with("upperarm") or bone_name.begins_with("lowerarm") or bone_name.begins_with("hand")):
					# The animated source arms swing freely; their vertices must
					# not displace an already IK-held rifle. Use the last finalized
					# armed pose in the current chest frame for this envelope.
					bones[w.bone]=sk.get_bone_global_pose(_bone("spine_03"))*_armed_skin_cache[w.bone]
				else:bones[w.bone]=sk.get_bone_global_pose(w.bone)
			p+=(bones[w.bone]*(w.local as Vector3))*float(w.weight)
		_torso_points.append(p)
		var key:=Vector2i(floori(p.x/0.025),floori(p.y/0.025));_skin_vertex_bins[key]=maxf(float(_skin_vertex_bins.get(key,-INF)),p.z)
	# Exact projected triangle bins, not a neighbouring-vertex maximum which
	# can leave the butt floating several centimetres in front of the chest.
	for face in _skin_faces:
		var a:=_torso_points[face.x];var b:=_torso_points[face.y];var c:=_torso_points[face.z]
		var lo:=Vector2i(floori(minf(a.x,minf(b.x,c.x))/0.025),floori(minf(a.y,minf(b.y,c.y))/0.025))
		var hi:=Vector2i(floori(maxf(a.x,maxf(b.x,c.x))/0.025),floori(maxf(a.y,maxf(b.y,c.y))/0.025))
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var key:=Vector2i(x,y)
				if not _skin_bins.has(key):_skin_bins[key]=[]
				_skin_bins[key].append(face)

func _torso_front_at(stock:Vector3,require_surface:bool=false) -> float:
	# Dense stock surface checks always retain exact triangle clearance. Only
	# the central StockContact uses the conservative adjacent-edge envelope;
	# repeating it at all 124 dense samples is redundant and expensive.
	# Cache projected profiles within this frame. Repeated rigid-fit iterations
	# change depth, not their projected XY, so do not repeat triangle searches.
	var key:=Vector3(stock.x,stock.y,1.0 if require_surface else 0.0)
	var projected:=Vector2(stock.x,stock.y)
	var envelope_weight:=(1.0-smoothstep(0.45,0.99,aim_blend))
	if reload_progress>=0.0:envelope_weight*=1.0-smoothstep(0.0,0.10,reload_progress)*(1.0-smoothstep(0.95,1.0,reload_progress))
	if not _skin_profiles.has(key):
		var exact:=-INF;var edges:Array[Vector2]=[]
		var cell:=Vector2i(floori(stock.x/0.025),floori(stock.y/0.025))
		var faces:Array=[];var seen:Dictionary={}
		var padding:=2 if envelope_weight>0.0 and not require_surface else 0
		for dx in range(-padding,padding+1):
			for dy in range(-padding,padding+1):
				for face:Vector3i in _skin_bins.get(cell+Vector2i(dx,dy),[]):
					if not seen.has(face):seen[face]=true;faces.append(face)
		for face:Vector3i in faces:
			var a:=_torso_points[face.x];var b:=_torso_points[face.y];var c:=_torso_points[face.z]
			var den:=(b.y-c.y)*(a.x-c.x)+(c.x-b.x)*(a.y-c.y)
			if absf(den)<0.00000001:continue
			var u:=((b.y-c.y)*(stock.x-c.x)+(c.x-b.x)*(stock.y-c.y))/den
			var v:=((c.y-a.y)*(stock.x-c.x)+(a.x-c.x)*(stock.y-c.y))/den
			if u>=0.0 and v>=0.0 and u+v<=1.0:
				exact=maxf(exact,u*a.z+v*b.z+(1.0-u-v)*c.z)
			elif padding>0:
				for edge in [[a,b],[b,c],[c,a]]:
					var p:Vector3=edge[0];var q:Vector3=edge[1]
					var start:=Vector2(p.x,p.y);var delta:=Vector2(q.x-p.x,q.y-p.y)
					var t:=clampf((projected-start).dot(delta)/maxf(delta.length_squared(),0.000000001),0.0,1.0)
					var distance:=projected.distance_to(start+delta*t)
					if distance<0.05:edges.append(Vector2(lerpf(p.z,q.z,t),(1.0-smoothstep(0.0,0.05,distance))*envelope_weight))
		_skin_profiles[key]={"exact":exact,"edges":edges}
	var profile:Dictionary=_skin_profiles[key]
	var front:float=profile.exact
	var margin:=0.004 if require_surface else 0.014
	for edge:Vector2 in profile.edges:
		var correction:=maxf(0.0,edge.x+margin-stock.z)*edge.y
		front=maxf(front,stock.z-margin+correction)
	return (-INF if require_surface else stock.z-0.014) if front==-INF else front

func _cache_stock_points() -> void:
	var cells:Dictionary={}
	for n in weapon.find_children("*","MeshInstance3D",true,false):
		var mesh:=n as MeshInstance3D
		if not str(weapon.get_path_to(mesh)).contains("RifleBody"):continue
		var xf:=weapon.global_transform.affine_inverse()*mesh.global_transform
		for surface in mesh.mesh.get_surface_count():
			var arrays:=mesh.mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			for t in range(0,indices.size(),3):
				var a:Vector3=xf*vertices[indices[t]];var b:Vector3=xf*vertices[indices[t+1]];var c:Vector3=xf*vertices[indices[t+2]]
				if minf(a.z,minf(b.z,c.z))>=-0.09:continue
				var steps:=maxi(1,ceili(maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))/0.012))
				for i in range(steps+1):
					for j in range(steps-i+1):
						var v:=a+(b-a)*float(i)/steps+(c-a)*float(j)/steps
						if v.z>=-.09:continue
						var key:=Vector2i(roundi(v.x/.008),roundi(v.y/.008))
						if not cells.has(key) or v.z<(cells[key] as Vector3).z:cells[key]=v
	for v in cells.values():_stock_points.append(v)

func _stock_skin_correction() -> float:
	var correction:=-INF
	for local in _stock_points:
		var p:=weapon.transform*local
		var front:=_torso_front_at(p,true)
		if front!=-INF:correction=maxf(correction,front+0.004+0.008*(1.0-smoothstep(0.15,0.35,maxf(0.0,-aim_pitch)))*smoothstep(0.0,1.0,aim_blend)*smoothstep(0.0,1.0,ads_alignment_weight)-p.z)
	return 0.0 if correction==-INF else correction

func _fit_rigid_grips(sk:Skeleton3D) -> void:
	# Project the whole rigid rifle into the intersection of the arms' reach
	# spheres. Never drag one grip or extend a bone to hide an unreachable pose.
	for iteration in 16:
		var previous_position:=weapon.position
		for side in ["r","l"]:
			var hb:=_hand_basis(sk,side,weapon.basis,false)
			var anatomy:=Anatomy.profile(sk,side)
			var contact:=weapon.transform*marker("RightGrip" if side=="r" else "LeftGrip")
			var wrist:Vector3=contact-hb*Anatomy.grip_local(sk,side,0.024)
			var shoulder:=sk.get_bone_global_pose(_bone("upperarm_"+side)).origin
			var max_length:=sk.get_bone_rest(_bone("lowerarm_"+side)).origin.length()+sk.get_bone_rest(_bone("hand_"+side)).origin.length()-0.025
			var delta:=wrist-shoulder
			if delta.length()>max_length:weapon.position-=delta.normalized()*(delta.length()-max_length)
		# The shoulder joint is inside the skin, not a butt-pad surface. The
		# rear edge must stay in front of it, even if a reach constraint asks
		# to move the rifle backwards. Do not solve hands by burying the stock.
		var shoulder:=sk.get_bone_global_pose(_bone("upperarm_r")).origin
		var stock:=weapon.transform*marker("StockContact")
		# Keep a right-shoulder lane. Reach fitting must never solve the left
		# arm by pushing the receiver medially through the sternum.
		weapon.position.x-=maxf(0.0,stock.x-(shoulder.x+lerpf(-0.015,0.065,smoothstep(0.0,1.0,aim_blend))))
		stock=weapon.transform*marker("StockContact")
		var skin_front:=_torso_front_at(stock)
		weapon.position.z+=maxf(0.0,skin_front+0.014-stock.z)
		if iteration in [0,3,7,11,15]:
			var correction:=_stock_skin_correction()
			# Ease shoulder seating during the raise; a hard 0.99 switch
			# previously reversed the gun 42mm in one sampled transition.
			var seating:=smoothstep(0.55,0.99,aim_blend)
			weapon.position.z+=clampf(maxf(0.0,correction)+minf(0.0,correction)*seating,-0.025,0.20)
		stock=weapon.transform*marker("StockContact")
		skin_front_clearance=stock.z-_torso_front_at(stock)
		if iteration>=3 and weapon.position.distance_squared_to(previous_position)<0.0000000001:break

func _hand_basis(sk:Skeleton3D,side:String,wb:Basis,mag:bool) -> Basis:
	var anatomy:=Anatomy.profile(sk,side)
	var dorsal:=(-wb.x if side=="r" else -wb.y).normalized()
	var distal:=(wb.z*0.94-wb.y*0.34).normalized() if side=="r" else -wb.x.normalized()
	if mag:
		# Side approach keeps the wrist and forearm outside the magazine.
		var mf:=wb*Basis(Vector3.UP,-0.90)
		dorsal=mf.x;distal=(mf.z*0.85-mf.y*0.52).normalized()
	return (Basis(dorsal,distal,dorsal.cross(distal))*anatomy.source_frame.inverse()).orthonormalized()

func _grip(sk:Skeleton3D,side:String,contact:Vector3,hb:Basis,chest:Transform3D) -> float:
	var anatomy:=Anatomy.profile(sk,side)
	var local:Vector3=Anatomy.grip_local(sk,side,0.024)
	var wrist:=contact-hb*local
	var pole_local:=Vector3(0.74,0.99,0.13)
	if side=="r":
		# The firing elbow follows aim/reload rather than hanging under the
		# butt stock. A bounded swivel preserves wrist contact and bone length.
		var swivel:=maxf(smoothstep(0.0,0.35,aim_pitch),smoothstep(0.0,1.0,aim_blend)*0.9)
		if reload_progress>=0.0:swivel=maxf(swivel,smoothstep(0.0,0.15,reload_progress)*(1.0-smoothstep(0.85,1.0,reload_progress)))
		pole_local=Vector3(lerpf(-0.70,-0.95,swivel),lerpf(0.85,1.47,swivel),0.02)
	if side=="l":pole_local.y=lerpf(0.99,1.34,smoothstep(0.0,1.0,aim_blend))
	var carry:float=animator.firearm_body.carry_motion
	var reference_delta:Vector3=animator.firearm_body.reference_sample.get("elbow_"+side+"_delta_chest",Vector3.ZERO)
	# Authored elbow deviation is applied once in the final chest frame; the
	# actual rigid gun grips remain authoritative for both hands.
	pole_local+=sk.get_bone_global_rest(_bone("spine_03")).basis*reference_delta*0.28*carry*animator.firearm_body.reference_pose_weight
	var pole:=chest*pole_local
	_solve_arm(sk,side,wrist,pole,hb,chest.basis.orthonormalized())
	_set_basis(sk,_bone("hand_"+side),hb)
	for finger in ["index","middle","ring","pinky","thumb"]:
		for j in 3:
			var b:=_bone(finger+"_%02d_"%(j+1)+side)
			var curl:float=([0.42,0.72,0.62] if finger=="thumb" else [0.85,1.15,0.82])[j]
			# Right index is extended along the receiver when not firing.
			if side=="r" and finger=="index":curl=([0.20,0.36,0.24] if recoil<0.01 else [0.48,0.62,0.30])[j]
			sk.set_bone_pose_rotation(b,sk.get_bone_rest(b).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,curl))
	var shaft:Vector3=(hb*(anatomy.indexward as Vector3)).normalized()
	Anatomy.wrap_fingers(sk,side,contact,shaft,0.024)
	animator.melee_pose._oppose_gripping_thumb(sk,side)
	if side=="r" and recoil<0.01:
		for j in 3:
			var b:=_bone("index_%02d_"%(j+1)+side)
			sk.set_bone_pose_rotation(b,sk.get_bone_rest(b).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,[0.18,0.22,0.15][j]))
	if side=="r" and reload_progress>=0.0:
		# Keep the indexed finger outside the magazine's removal/insertion
		# corridor. Only finger abduction changes; palm/wrist grip stays fixed.
		var away:=smoothstep(0.0,0.10,reload_progress)*(1.0-smoothstep(0.92,1.0,reload_progress))
		var index:=_bone("index_01_r")
		_set_basis(sk,index,Basis(weapon.basis.y,-0.20*away)*sk.get_bone_global_pose(index).basis)
	return (sk.get_bone_global_pose(_bone("hand_"+side))*local).distance_to(contact)

func _solve_arm(sk:Skeleton3D,side:String,target:Vector3,pole:Vector3,hb:Basis,chest:Basis) -> void:
	var upper:=_bone("upperarm_"+side);var lower:=_bone("lowerarm_"+side);var hand:=_bone("hand_"+side)
	var origin:=sk.get_bone_global_pose(upper).origin
	var a:=sk.get_bone_rest(lower).origin.length();var b:=sk.get_bone_rest(hand).origin.length()
	var delta:=target-origin;var length:=clampf(delta.length(),absf(a-b)+0.015,a+b-0.015)
	reach_error=maxf(reach_error,absf(delta.length()-length))
	var forward:=delta.normalized();var bend:=(pole-origin).slide(forward).normalized()
	if bend.length_squared()<0.1:bend=Vector3.DOWN.slide(forward).normalized()
	var adjacent:=(a*a-b*b+length*length)/(2.0*length)
	var elbow:=origin+forward*adjacent+bend*sqrt(maxf(a*a-adjacent*adjacent,0.0))
	var rest_u:=sk.get_bone_global_rest(upper)
	var rest_dir:=(sk.get_bone_global_rest(lower).origin-rest_u.origin).normalized()
	_set_basis(sk,upper,chest*Basis(Quaternion(rest_dir,(chest.inverse()*(elbow-origin)).normalized()))*rest_u.basis)
	elbow=sk.get_bone_global_pose(lower).origin
	var neutral:=hb*sk.get_bone_rest(hand).basis.inverse()
	var neutral_axis:=(neutral*sk.get_bone_rest(hand).origin).normalized()
	_set_basis(sk,lower,Basis(Quaternion(neutral_axis,(origin+forward*length-elbow).normalized()))*neutral)

func _set_basis(sk:Skeleton3D,bone:int,basis:Basis) -> void:
	var parent:=sk.get_bone_parent(bone)
	var pb:=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone,(pb.inverse()*basis).orthonormalized().get_rotation_quaternion())

func debug_state() -> Dictionary:
	return {"gait_offset":gait_offset,"gait_angles":gait_angles,"firing_level":firing_level,"sprint_weight":sprint_weight,"reload_empty":reload_empty,"recoil_gun":recoil_gun,"recoil_chest":recoil_chest,"recoil_hips":recoil_hips,"precision_focus":precision_focus,"gaze_error":gaze_error,"head_rest_error":head_rest_error,"eye_line_error":eye_line_error,"eye_relief":eye_relief,"eye":eye_world,"sight":sight_world,"aim_blend":aim_blend,"aiming":aiming,"ready":pose_ready,"right_grip_error":right_error,"left_grip_error":left_error,"reach_clamp":reach_error,"reload":reload_progress,"recoil":recoil,"flash":is_instance_valid(flash) and flash.visible,"flash_time":flash_time,"muzzle":muzzle_world,"shoulder":shoulder_world,"stock":get_skeleton().global_transform*weapon.transform*marker("StockContact"),"stock_forward_clearance":stock_clearance,"skin_front_clearance":skin_front_clearance,"dominant_hand":"hand_r","reload_stage":reload_stage,"left_contact_object":left_contact_object,"magazine_handoffs":magazine_handoffs,"body":animator.firearm_body.debug if is_instance_valid(animator.get("firearm_body")) else {}}

func _update_weapon_action() -> void:
	var bolt:=weapon.get_node_or_null("WeaponDetail/BoltCarrier") as Node3D
	if bolt==null:return
	var travel:=0.0
	if reload_empty and reload_progress>=0.0 and reload_progress<0.945:travel=0.025
	elif shot_age<0.12:travel=sin(clampf(shot_age/0.12,0.0,1.0)*PI)*0.025
	bolt.position.z=0.105-travel

func _stow_chest(sk:Skeleton3D) -> Transform3D:
	var b:=_bone("spine_03")
	return sk.get_bone_global_pose(b)*sk.get_bone_global_rest(b).affine_inverse()

func begin_stow() -> void:
	stow_start=_last_stow_chest.affine_inverse()*weapon.transform
	stow_compact_ads=smoothstep(0.0,1.0,aim_blend)*smoothstep(0.0,1.0,ads_alignment_weight)
	stowing=true;stow_time=0.0;back_stowed=false
	clear_transients()

func abort_stow() -> void:
	stowing=false;stow_time=0.0;back_stowed=false;stow_debug.clear()

func _apply_stow(sk:Skeleton3D) -> void:
	var chest:=_stow_chest(sk)
	var incoming:Dictionary={}
	for side in ["r","l"]:
		for part in _stow_bone_parts():
			var b:=_bone(part+side);incoming[b]=sk.get_bone_pose(b)
	weapon.transform=chest*Stow.sample(stow_time,stow_start)
	reach_error=0.0
	var hb:=_hand_basis(sk,"r",weapon.basis,false)
	_grip(sk,"r",weapon.transform*marker("RightGrip"),hb,chest)
	var grip_local:=Anatomy.grip_local(sk,"r",0.024)
	var target:=weapon.transform*marker("RightGrip")-hb*grip_local
	_solve_arm(sk,"r",target,chest*Stow.right_pole(stow_time),hb,chest.basis.orthonormalized())
	_set_basis(sk,_bone("hand_r"),hb)
	right_error=(sk.get_bone_global_pose(_bone("hand_r"))*grip_local).distance_to(weapon.transform*marker("RightGrip"))
	# Grip follows the solved hand until the fixed back mount takes over.
	# Any unreachable target is reported rather than hidden by bone stretching.
	var dominant_reach:=reach_error
	var right_weight:=1.0-smoothstep(Stow.DOCK_TIME,Stow.DURATION,stow_time)
	if stow_time>Stow.DOCK_TIME:
		# Release by a bent-arm wrist path outside the ribs. Blending the whole
		# arm directly to idle previously straightened the elbow and flipped wrist.
		var u:=smoothstep(Stow.DOCK_TIME,Stow.DURATION,stow_time)
		var hand_id:=_bone("hand_r")
		var parent_id:=sk.get_bone_parent(hand_id)
		var original_global:=sk.get_bone_global_pose(parent_id)*(incoming[hand_id] as Transform3D)
		# Reconstruct the animation's wrist from the saved local chain, not the
		# just-solved arm. This remains valid while the underlying idle advances.
		var upper_id:=_bone("upperarm_r");var lower_id:=_bone("lowerarm_r")
		var upper_parent:=sk.get_bone_parent(upper_id)
		original_global=sk.get_bone_global_pose(upper_parent)*(incoming[upper_id] as Transform3D)*(incoming[lower_id] as Transform3D)*(incoming[hand_id] as Transform3D)
		var start_wrist:=target
		var via:=chest*Vector3(-0.48,0.98,-0.05)
		var wrist:=start_wrist*(1.0-u)*(1.0-u)+via*2.0*u*(1.0-u)+original_global.origin*u*u
		var release_basis:=hb.slerp(original_global.basis.orthonormalized(),smoothstep(0.0,0.65,u))
		_solve_arm(sk,"r",wrist,chest*Vector3(-0.48,0.96,0.03),release_basis,chest.basis.orthonormalized())
		# Once the grasp releases, keep the palm aligned with the solved
		# forearm instead of forcing the idle world-space hand onto a bent arm.
		var neutral_hand:=sk.get_bone_global_pose(lower_id).basis*(incoming[hand_id] as Transform3D).basis
		_set_basis(sk,hand_id,release_basis.slerp(neutral_hand.orthonormalized(),smoothstep(0.0,0.42,u)))
		for part in ["upperarm_","lowerarm_","hand_"]:
			var bone:=_bone(part+"r")
			sk.set_bone_pose(bone,sk.get_bone_pose(bone).interpolate_with(incoming[bone],smoothstep(0.72,1.0,u)))
	for part in _stow_bone_parts():
		if part in ["upperarm_","lowerarm_","hand_"]:continue
		var b:=_bone(part+"r");sk.set_bone_pose(b,(incoming[b] as Transform3D).interpolate_with(sk.get_bone_pose(b),right_weight))
	# Support hand releases before the dominant hand moves beyond shoulder width.
	var left_weight:=1.0-smoothstep(0.0,0.12,stow_time)
	if left_weight>0.0:
		_grip(sk,"l",chest*stow_start*marker("LeftGrip"),_hand_basis(sk,"l",(chest*stow_start).basis,false),chest)
		for part in _stow_bone_parts():
			var b:=_bone(part+"l");sk.set_bone_pose(b,(incoming[b] as Transform3D).interpolate_with(sk.get_bone_pose(b),left_weight))
	stow_debug={"time":stow_time,"docked":stow_time>=Stow.DOCK_TIME,"right_grip_error":right_error,"reach_error":dominant_reach,"right_weight":right_weight,"left_weight":left_weight}

func _build_stow_harness(sk:Skeleton3D) -> void:
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("343c34");material.roughness=0.9
	for i in 7:
		var node:=MeshInstance3D.new();node.name="RifleBackHarness%d"%i
		var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
		node.mesh=mesh;node.material_override=material;sk.add_child(node)
		stow_harness.append(node)

func _update_stow_harness(sk:Skeleton3D) -> void:
	var chest:=_stow_chest(sk)
	# Torso-bound webbing and two receiver cradles exist before docking.
	# The rifle meets these same fixed points; no floating world-space prop.
	var path:=[Vector3(-0.10,1.08,0.13),Vector3(0.14,1.40,0.10),Vector3(0.16,1.49,-0.02),Vector3(0.13,1.40,-0.15),Vector3(-0.12,1.10,-0.15),Vector3(-0.10,1.08,0.13)]
	var mechanical:=_mechanical_harness()
	if mechanical:
		# Follow the rib casting instead of spanning empty abdominal volume.
		# The two receiver cradles retain their exact original rifle endpoints.
		path=[Vector3(-0.065,1.29,0.095),Vector3(0.10,1.43,0.075),Vector3(0.12,1.49,-0.02),Vector3(0.10,1.42,-0.065),Vector3(-0.065,1.29,-0.065),Vector3(-0.065,1.29,0.095)]
	for i in stow_harness.size():stow_harness[i].visible=equipped or stowing or back_stowed
	for i in 5:
		_strap_segment(stow_harness[i],chest*path[i],chest*path[i+1]);stow_harness[i].scale.x=0.018 if mechanical else 0.04
	var dock:=chest*Stow.dock()
	_strap_segment(stow_harness[5],chest*(Vector3(-0.06,1.40,-0.065) if mechanical else Vector3(-0.08,1.40,-0.15)),dock*Vector3(0,-0.025,0.14))
	_strap_segment(stow_harness[6],chest*(Vector3(-0.065,1.29,-0.065) if mechanical else Vector3(-0.12,1.12,-0.15)),dock*Vector3(0,-0.025,-0.14))

	if mechanical:
		stow_harness[5].scale.x=0.018;stow_harness[6].scale.x=0.018

func _stow_bone_parts() -> Array[String]:
	return ["upperarm_","lowerarm_","hand_","index_01_","index_02_","index_03_","middle_01_","middle_02_","middle_03_","ring_01_","ring_02_","ring_03_","pinky_01_","pinky_02_","pinky_03_","thumb_01_","thumb_02_","thumb_03_"]
