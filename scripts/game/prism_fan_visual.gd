extends RefCounted
## Original stylized projection device and brief cosmetic projection.
const TINT := Color("#d5a5ff")

static func build() -> Node3D:
	var shell := Node3D.new()
	shell.name = "PrismFan"
	_box(shell, Vector3(0,0,-0.17), Vector3(0.12,0.14,0.50), Color("#384153"))
	_box(shell, Vector3(0,-0.06,-0.39), Vector3(0.16,0.19,0.18), Color("#514669"))
	for i in range(-2,3):
		var prong := _box(shell, Vector3(0.064*float(i),0.01,-0.52+0.024*absf(i)), Vector3(0.040,0.12,0.21), TINT)
		prong.rotation.y = -0.20*float(i)
	return shell

static func _box(parent: Node3D, center: Vector3, extent: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	part.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	part.material_override = material
	part.position = center
	parent.add_child(part)
	return part

static func emit_fan(root: Node3D, origin: Vector3, direction: Vector3, distance: float, half_angle: float) -> void:
	var effect := MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(TINT.r,TINT.g,TINT.b,0.23)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,material)
	var side := direction.cross(Vector3.UP).normalized()
	if side.is_zero_approx(): side = Vector3.RIGHT
	for i in 9:
		var angle := lerpf(-half_angle, half_angle, float(i)/8.0)
		var ray := direction*cos(angle)+side*sin(angle)
		mesh.surface_add_vertex(ray*0.14)
		mesh.surface_add_vertex(ray*distance)
	mesh.surface_end()
	effect.mesh=mesh
	root.add_child(effect)
	effect.global_position=origin
	var tween:=effect.create_tween()
	tween.tween_property(material,"albedo_color:a",0.0,0.16)
	tween.tween_callback(effect.queue_free)
