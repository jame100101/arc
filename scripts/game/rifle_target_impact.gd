extends Node3D
## Non-graphic training burst and temporary mark, anchored to the contacted bone.
## No physics bodies, timers, lights, audio, or unbounded particles.
const BURST_DURATION := 0.48
const LIFETIME := 4.0
const FLECK_COUNT := 6
var elapsed := 0.0
var skeleton: Skeleton3D
var bone := -1
var final_bone_pose := Transform3D.IDENTITY
var local_contact := Vector3.ZERO
var local_normal := Vector3.UP
var ring: MeshInstance3D
var core: MeshInstance3D
var flecks: Array[MeshInstance3D] = []
var velocities: Array[Vector3] = []
var material: StandardMaterial3D
var mark_material: StandardMaterial3D

func setup(sk:Skeleton3D,index:int,point:Vector3,direction:Vector3) -> void:
	skeleton=sk;bone=index
	final_bone_pose=sk.get_bone_global_pose(index)
	# PhysicalBoneSimulator writes temporary modifier poses. Ordinary process
	# reads restore the base animation; sample only the finalized skeleton.
	sk.skeleton_updated.connect(_on_skeleton_updated)
	var frame:=sk.global_transform*final_bone_pose
	local_contact=frame.affine_inverse()*point
	local_normal=(frame.basis.inverse()*-direction.normalized()).normalized()
	if local_normal.is_zero_approx():local_normal=Vector3.UP
	material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color=Color(1.0,0.76,0.34,1.0)
	material.emission_enabled=true;material.emission=Color(1.0,0.55,0.12);material.emission_energy_multiplier=1.5
	material.no_depth_test=false
	# Reuse the flash core as a flattened dark amber contact mark after the
	# flash. Eight meshes per impact stays unchanged, even during rapid fire.
	mark_material=StandardMaterial3D.new()
	mark_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mark_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mark_material.albedo_color=Color(0.23,0.15,0.055,1.0)
	mark_material.no_depth_test=false
	var torus:=TorusMesh.new();torus.inner_radius=0.018;torus.outer_radius=0.026;torus.rings=12;torus.ring_segments=6
	ring=_mesh(torus)
	var sphere:=SphereMesh.new();sphere.radius=0.027;sphere.height=0.054;sphere.radial_segments=8;sphere.rings=4
	core=_mesh(sphere)
	var fleck_mesh:=BoxMesh.new();fleck_mesh.size=Vector3(0.009,0.009,0.028)
	for i in FLECK_COUNT:
		flecks.append(_mesh(fleck_mesh))
		var angle:=TAU*float(i)/float(FLECK_COUNT)
		velocities.append(Vector3(cos(angle)*0.34,0.35+float(i%3)*0.11,sin(angle)*0.34))
	_update_visual()

func _mesh(mesh:Mesh) -> MeshInstance3D:
	var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);return node

func _process(delta:float) -> void:
	elapsed+=maxf(0.0,delta)
	if elapsed>=LIFETIME or not is_instance_valid(skeleton):
		queue_free();return
	_update_visual()

func _on_skeleton_updated() -> void:
	if is_queued_for_deletion():return
	final_bone_pose=skeleton.get_bone_global_pose(bone)
	_update_visual()

func _update_visual() -> void:
	var frame:=skeleton.global_transform*final_bone_pose
	var normal:Vector3=(frame.basis*local_normal).normalized()
	global_transform=Transform3D(Basis(Quaternion(Vector3.UP,normal)),frame*local_contact+normal*0.012)
	var t:=clampf(elapsed/BURST_DURATION,0.0,1.0)
	material.albedo_color.a=pow(1.0-t,1.5)
	ring.scale=Vector3.ONE*(1.0+t*3.5)
	ring.visible=elapsed<BURST_DURATION
	if elapsed<0.10:
		core.scale=Vector3.ONE*maxf(0.30,1.0-elapsed/0.10)
	else:
		core.material_override=mark_material
		core.scale=Vector3(0.50,0.08,0.50)
		mark_material.albedo_color.a=1.0-smoothstep(3.6,LIFETIME,elapsed)
	for i in flecks.size():
		flecks[i].visible=elapsed<BURST_DURATION
		flecks[i].position=velocities[i]*elapsed+Vector3.DOWN*elapsed*elapsed*0.35
		flecks[i].scale=Vector3.ONE*(1.0-t*0.85)
