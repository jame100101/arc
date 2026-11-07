class_name ArmorUpperVisual
extends RefCounted
## Original FIELD / ARC helmet and fingerless gauntlets for the UBC male.
## Returns unparented geometry in Skeleton3D REST coordinates, metres, front +Z.
## The caller attaches each dictionary entry to its named bone and applies that
## bone's inverse global rest transform. No gameplay, collision or asset imports.
## Measured head: x +/-0.0906, crown y 1.8101, rear z -0.1061.
## Wrist origins: (+/-0.70649, 1.45550, -0.06540). Fingers are separate bones.

static func parts(slot: String) -> Dictionary:
	if slot == "helmet":
		return {"Head": _helmet()}
	if slot == "glove_l" or slot == "glove_r":
		var side := 1.0 if slot == "glove_l" else -1.0
		var suffix := "_l" if side > 0.0 else "_r"
		var result := {"lowerarm" + suffix: _forearm(side), "hand" + suffix: _hand(side)}
		# First-phalange caps follow the fingers, rather than bridging a bending
		# joint. Thumb and fingertips remain entirely free for grips and mantles.
		for data in [["index", 0.82389, 1.44834, -0.02476], ["middle", 0.82193, 1.45082, -0.05029], ["ring", 0.81589, 1.45075, -0.07777], ["pinky", 0.80503, 1.44946, -0.10002]]:
			result[data[0] + "_01" + suffix] = _knuckle(side, Vector3(data[1], data[2], data[3]))
		return result
	return {}

static func _material(color: String, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.metallic = metallic
	material.roughness = 0.64
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func _palette() -> Array[Material]:
	return [_material("29464c", 0.30), _material("12252b", 0.20), _material("172229"), _material("d09a55", 0.45), _material("9baea7", 0.25)]

static func _helmet() -> Node3D:
	var root := Node3D.new()
	root.name = "FittedFieldHelmet"
	var m := _palette()
	var rings: Array[PackedVector3Array] = []
	# A flattened crown and angled lower shell: not a sphere. The open brow is
	# above the eyebrows, while the rear extends below the occipital region.
	for ring_index in 5:
		var radius: float = [0.0, 0.43, 0.77, 0.97, 1.0][ring_index]
		var ring := PackedVector3Array()
		for i in 20:
			var angle := TAU * float(i) / 20.0
			var front := maxf(cos(angle), 0.0)
			var y: float = [1.828, 1.822, 1.800, 1.757, 1.680 + 0.052 * pow(front, 0.7)][ring_index]
			ring.append(Vector3(sin(angle) * 0.103 * radius, y, -0.018 + cos(angle) * 0.119 * radius))
		rings.append(ring)
	_surface(root, rings, m[0])
	var rim := PackedVector3Array(rings[4])
	rim.append(rim[0])
	_ribbon(root, rim, Vector3.UP, 0.011, 0.009, m[1])
	# Short brow lip provides a recognisable helmet silhouette without hiding eyes.
	_panel(root, PackedVector2Array([Vector2(-0.077, 0.071), Vector2(0.077, 0.071), Vector2(0.080, 0.107), Vector2(0.053, 0.124), Vector2(-0.053, 0.124), Vector2(-0.080, 0.107)]), Vector3(0, 1.730, 0), Vector3.RIGHT, Vector3.BACK, Vector3.UP, 0.008, 0.005, m[0], m[1])
	for s in [-1.0, 1.0]:
		# Faceted ear guard follows the skull sides, leaving jaw/neck and cheeks open.
		_panel(root, PackedVector2Array([Vector2(-0.080, 1.736), Vector2(0.015, 1.734), Vector2(0.026, 1.697), Vector2(0.008, 1.651), Vector2(-0.047, 1.650), Vector2(-0.082, 1.678)]), Vector3(s * 0.095, 0, 0), Vector3.BACK, Vector3.UP, Vector3(s, 0, 0), 0.010, 0.009, m[0], m[1])
		_box(root, Vector3(s * 0.108, 1.704, -0.035), Vector3(0.009, 0.018, 0.058), m[1])
		_box(root, Vector3(s * 0.114, 1.704, -0.023), Vector3(0.004, 0.009, 0.019), m[3])
		# Two segmented crown rails sit on the shell, rather than floating above it.
		_ribbon(root, PackedVector3Array([Vector3(s * 0.035, 1.804, 0.062), Vector3(s * 0.039, 1.825, 0.019), Vector3(s * 0.039, 1.821, -0.059), Vector3(s * 0.035, 1.790, -0.104)]), Vector3.RIGHT, 0.009, 0.006, m[1])
		# Flush rear service notch, useful silhouette/detail from the game camera.
		_box(root, Vector3(s * 0.029, 1.726, -0.136), Vector3(0.036, 0.012, 0.006), m[1])
	_box(root, Vector3(0, 1.739, -0.140), Vector3(0.034, 0.009, 0.004), m[4])
	return root

static func _forearm(side: float) -> Node3D:
	var root := Node3D.new()
	root.name = "ArticulatedForearmCuff"
	var m := _palette()
	var rings: Array[PackedVector3Array] = []
	# Leave the wrist flexion envelope free. The distal edge ends 52 mm
	# before the hand pivot, with its ellipse refitted to that forearm section.
	# Shortening alone would drive the old narrow wrist rim into forearm skin.
	for data in [[0.568, 0.062, 0.066, -0.080], [0.603, 0.055, 0.058, -0.077], [0.630, 0.049, 0.053, -0.076], [0.654, 0.044, 0.050, -0.074]]:
		var ring := PackedVector3Array()
		# Open underside and a free elbow; this is a fitted bracer, not a tube.
		for i in 11:
			var angle := deg_to_rad(-115.0 + 230.0 * float(i) / 10.0)
			ring.append(Vector3(side * float(data[0]), 1.447 + cos(angle) * float(data[1]), float(data[3]) + sin(angle) * float(data[2])))
		rings.append(ring)
	_surface(root, rings, m[0], false)
	for ring_index in [0, 3]:
		_ribbon(root, rings[ring_index], Vector3.RIGHT, 0.010, 0.006, m[1])
	# Closure remains wholly on the forearm; its inner surface also clears
	# the actual forearm mesh, rather than just clearing the moving hand.
	var closure := PackedVector3Array()
	for i in 17:
		var angle := TAU * float(i) / 16.0
		closure.append(Vector3(side * 0.654, 1.447 + cos(angle) * 0.045, -0.074 + sin(angle) * 0.051))
	_ribbon(root, closure, Vector3.RIGHT, 0.016, 0.006, m[2])
	_box(root, Vector3(side * 0.652, 1.497, -0.074), Vector3(0.018, 0.007, 0.024), m[3])
	# Recessed top ridge and one restrained identifier match the chest carrier.
	_panel(root, PackedVector2Array([Vector2(side * 0.584, -0.096), Vector2(side * 0.612, -0.098), Vector2(side * 0.639, -0.086), Vector2(side * 0.639, -0.054), Vector2(side * 0.612, -0.049), Vector2(side * 0.584, -0.053)]), Vector3(0, 1.496, 0), Vector3.RIGHT, Vector3.BACK, Vector3.UP, 0.006, 0.004, m[1], m[1])
	_box(root, Vector3(side * 0.613, 1.506, -0.074), Vector3(0.032, 0.005, 0.008), m[4])
	return root

static func _hand(side: float) -> Node3D:
	var root := Node3D.new()
	root.name = "DorsalFingerlessGlove"
	var m := _palette()
	# Stops short of the proximal finger joints. The slanted pinky edge keeps
	# its smaller first joint exposed. The thumb web and palm are left open.
	var outline := PackedVector2Array([Vector2(side * 0.719, -0.087), Vector2(side * 0.737, -0.105), Vector2(side * 0.790, -0.105), Vector2(side * 0.804, -0.076), Vector2(side * 0.810, -0.035), Vector2(side * 0.789, -0.022), Vector2(side * 0.738, -0.030), Vector2(side * 0.719, -0.043)])
	_panel(root, outline, Vector3(0, 1.474, 0), Vector3.RIGHT, Vector3.BACK, Vector3.UP, 0.010, 0.006, m[0], m[2])
	_box(root, Vector3(side * 0.757, 1.486, -0.065), Vector3(0.023, 0.005, 0.006), m[3])
	return root

static func _knuckle(side: float, joint: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "IndependentKnuckleGuard"
	var m := _palette()
	var center := Vector3(side * (joint.x + 0.009), joint.y + 0.016, joint.z)
	var outline := PackedVector2Array([Vector2(-0.012, -0.007), Vector2(-0.008, -0.010), Vector2(0.011, -0.009), Vector2(0.015, -0.005), Vector2(0.015, 0.005), Vector2(0.011, 0.009), Vector2(-0.008, 0.010), Vector2(-0.012, 0.007)])
	_panel(root, outline, center, Vector3(side, 0, 0), Vector3.BACK, Vector3.UP, 0.005, 0.002, m[1], m[2])
	return root

static func _box(root: Node3D, position: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	root.add_child(instance)

## Bevelled convex plate in any plane. Face winding remains mirror-safe.
static func _panel(root: Node3D, outline: PackedVector2Array, origin: Vector3, u: Vector3, v: Vector3, normal: Vector3, depth: float, bevel: float, face: Material, edge: Material) -> void:
	outline = outline.duplicate()
	var area := 0.0
	var center := Vector2.ZERO
	for i in outline.size():
		area += outline[i].cross(outline[(i + 1) % outline.size()])
		center += outline[i]
	if area * u.cross(v).dot(normal) > 0.0:
		outline.reverse()
	center /= outline.size()
	var outside := PackedVector3Array()
	var inside := PackedVector3Array()
	for p in outline:
		outside.append(origin + u * p.x + v * p.y)
		var q := p.move_toward(center, bevel)
		inside.append(origin + u * q.x + v * q.y + normal * depth)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, inside.size() - 1):
		for point in [inside[0], inside[i], inside[i + 1]]:
			st.add_vertex(point)
	st.generate_normals()
	var mesh := st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outside.size():
		var j := (i + 1) % outside.size()
		for point in [outside[i], outside[j], inside[j], outside[i], inside[j], inside[i]]:
			st.add_vertex(point)
	st.generate_normals()
	mesh = st.commit(mesh)
	mesh.surface_set_material(0, face)
	mesh.surface_set_material(1, edge)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	root.add_child(instance)

static func _surface(root: Node3D, rings: Array[PackedVector3Array], material: Material, wrap: bool = true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rings.size() - 1):
		for i in range(rings[r].size() if wrap else rings[r].size() - 1):
			var j := (i + 1) % rings[r].size()
			for point in [rings[r][i], rings[r + 1][i], rings[r + 1][j], rings[r][i], rings[r + 1][j], rings[r][j]]:
				st.add_vertex(point)
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	root.add_child(instance)

static func _ribbon(root: Node3D, points: PackedVector3Array, width_axis: Vector3, width: float, thickness: float, material: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var normal := tangent.cross(width_axis).normalized() * thickness * 0.5
		var lateral := width_axis * width * 0.5
		rings.append(PackedVector3Array([points[i] - lateral - normal, points[i] + lateral - normal, points[i] + lateral + normal, points[i] - lateral + normal]))
	_surface(root, rings, material)
