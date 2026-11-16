class_name MeleeVisual
extends RefCounted
## Original procedural near-future melee equipment, in metres.
## +Y is the blade/shaft axis; +Z is the broad face. GripRight is the origin.
## The whole weapon is rigid: pose IK targets the markers, never stretches it.

const LEFT_GRIP := -0.130
const SWORD_LEFT_GRIP := -0.185
# Two-hand contact only. Mesh, right hand and one-hand dimensions stay unchanged.
const AXE_LEFT_GRIP := -0.200

static func left_grip(kind: String) -> float:
	return SWORD_LEFT_GRIP if kind=="sword" else (AXE_LEFT_GRIP if kind=="axe" else LEFT_GRIP)

static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ARC_" + kind.capitalize()
	var p := _palette()
	match kind:
		"sword": _sword(root, p)
		"axe": _axe(root, p)
		"spear": _spear(root, p)
		"shield": _shield(root, p)
		_: return root
	_marker(root, "GripRight", Vector3.ZERO)
	_marker(root, "GripLeft", Vector3(0, left_grip(kind), 0))
	_marker(root, "Base", Vector3(0.27,0.52,0) if kind=="axe" else Vector3(0,0.96 if kind=="spear" else 0.13,0))
	_marker(root, "Tip", Vector3(0.0 if kind != "axe" else 0.24, {"sword":1.03, "axe":0.82, "spear":1.27, "shield":0.34}.get(kind, 0.0), 0))
	if kind=="axe": _marker(root,"EdgeMid",Vector3(0.32,0.67,0))
	return root

static func build_pickup(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ARC_" + kind.capitalize() + "Pickup"
	var weapon := build(kind)
	root.add_child(weapon)
	weapon.rotation = Vector3(PI * 0.5, 0.0, -0.24)
	# The opposite round-shaft face permits the same palm grip on the floor
	# and in the one-hand carry. Axis, grip position and physical bounds stay fixed.
	if kind == "spear": weapon.rotate_object_local(Vector3.UP, PI)
	weapon.position = Vector3(0, 0.085, 0)
	if kind == "shield": weapon.position.y = 0.154 # Lowest front identifier is 0.152m from the grip.
	return root

static func _palette() -> Array[Material]:
	return [_mat(Color("263c43"),0.75,0.29), _mat(Color("101c24"),0.2,0.72), _mat(Color("becdd1"),0.90,0.23), _mat(Color("d7a25c"),0.72,0.32), _mat(Color("48d7dc"),0.2,0.32,true)]

static func _mat(color: Color, metal: float, rough: float, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.5
	return mat

static func _box(root: Node3D, name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	root.add_child(node)
	return node

static func _cylinder(root: Node3D, name: String, y: float, length: float, radius: float, mat: Material) -> void:
	var node := MeshInstance3D.new()
	node.name = name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	node.mesh = mesh
	node.material_override = mat
	node.position.y = y
	root.add_child(node)

static func _grip(root: Node3D, p: Array[Material], from_y: float, to_y: float, radius := 0.018) -> void:
	_cylinder(root,"TexturedGrip",(from_y+to_y)*0.5,to_y-from_y,radius,p[1])
	var count := int((to_y-from_y)/0.024)
	for i in count:
		_cylinder(root,"GripWrap%02d"%i,from_y+0.012+0.024*i,0.005,radius+0.002,p[0])

static func _sword(root: Node3D, p: Array[Material]) -> void:
	_grip(root,p,-0.240,0.075)
	_cylinder(root,"Pommel",-0.265,0.032,0.031,p[0])
	_cylinder(root,"CopperPommelBand",-0.245,0.013,0.027,p[3])
	_box(root,"Quillon",Vector3(0,0.106,0),Vector3(0.255,0.037,0.065),p[0])
	for side in [-1.0,1.0]:
		var guard := _box(root,"SweptGuard",Vector3(side*0.11,0.12,0),Vector3(0.035,0.08,0.056),p[2])
		guard.rotation.z = -side*0.34
	# Separate bevels give a real cutting edge, not a flat emissive rectangle.
	_prism(root,"ForgedBlade",PackedVector2Array([Vector2(-0.047,0.14),Vector2(0.047,0.14),Vector2(0.041,0.86),Vector2(0,1.03),Vector2(-0.041,0.86)]),0.028,p[2])
	_prism(root,"BladeSpine",PackedVector2Array([Vector2(-0.021,0.14),Vector2(0.021,0.14),Vector2(0.017,0.84),Vector2(0,0.96),Vector2(-0.017,0.84)]),0.031,p[0])
	for z in [-0.017,0.017]:
		_box(root,"InductionFuller",Vector3(0,0.49,z),Vector3(0.006,0.63,0.003),p[4])
		_box(root,"SerialPlaque",Vector3(0,0.19,z),Vector3(0.033,0.055,0.004),p[3])

static func _axe(root: Node3D, p: Array[Material]) -> void:
	_cylinder(root,"CompositeHaft",0.265,0.94,0.021,p[0])
	_grip(root,p,-0.195,0.09,0.020)
	_cylinder(root,"HaftEnd",-0.215,0.03,0.028,p[3])
	_cylinder(root,"HeadSocket",0.64,0.20,0.038,p[1])
	_prism(root,"AxeHead",PackedVector2Array([Vector2(-0.10,0.73),Vector2(0.08,0.80),Vector2(0.24,0.82),Vector2(0.32,0.67),Vector2(0.27,0.52),Vector2(0.12,0.51),Vector2(0.06,0.59),Vector2(-0.10,0.61)]),0.060,p[0])
	_prism(root,"HonedEdge",PackedVector2Array([Vector2(0.24,0.82),Vector2(0.32,0.67),Vector2(0.27,0.52),Vector2(0.22,0.55),Vector2(0.26,0.67),Vector2(0.20,0.77)]),0.066,p[2])
	for z in [-0.032,0.032]:
		_box(root,"HeadConduit",Vector3(0.13,0.66,z),Vector3(0.16,0.012,0.006),p[4])
		_box(root,"AxlePlate",Vector3(0,0.66,z),Vector3(0.055,0.13,0.008),p[3])

static func _spear(root: Node3D, p: Array[Material]) -> void:
	_cylinder(root,"MonolithicShaft",0.18,1.74,0.017,p[0])
	_grip(root,p,-0.13,0.13,0.019)
	for y in [-0.62,0.43,0.83]: _cylinder(root,"ShaftCoupling",y,0.032,0.023,p[3])
	_cylinder(root,"ButtCap",-0.70,0.05,0.023,p[2])
	_prism(root,"SpearPoint",PackedVector2Array([Vector2(-0.031,0.96),Vector2(-0.058,1.05),Vector2(0,1.27),Vector2(0.058,1.05),Vector2(0.031,0.96)]),0.025,p[2])
	_prism(root,"PointSpine",PackedVector2Array([Vector2(-0.012,0.94),Vector2(-0.019,1.06),Vector2(0,1.22),Vector2(0.019,1.06),Vector2(0.012,0.94)]),0.03,p[0])
	for z in [-0.017,0.017]: _box(root,"PointConduit",Vector3(0,1.04,z),Vector3(0.005,0.14,0.003),p[4])

static func _shield(root: Node3D, p: Array[Material]) -> void:
	# Shield has an actual center grip and offset rear clearance for the fist.
	var shape := PackedVector2Array([Vector2(-0.21,0.30),Vector2(0.19,0.30),Vector2(0.26,0.21),Vector2(0.24,-0.17),Vector2(0.02,-0.35),Vector2(-0.24,-0.19),Vector2(-0.27,0.17)])
	var panel := Node3D.new();panel.name="ShieldPanel";root.add_child(panel);panel.position.z=0.105
	_prism(panel,"ShieldRim",shape,0.042,p[2])
	var inner := PackedVector2Array()
	for v in shape: inner.append(v*0.90)
	_prism(panel,"CeramicFace",inner,0.052,p[0])
	_box(panel,"CentralRib",Vector3(0,0.01,0.033),Vector3(0.064,0.49,0.015),p[1])
	for x in [-0.18,0.18]: _box(panel,"ShieldLight",Vector3(x,0.06,0.032),Vector3(0.008,0.25,0.008),p[4])
	_box(panel,"ShieldIdentifier",Vector3(0,0.19,0.043),Vector3(0.10,0.035,0.008),p[3])
	_grip(root,p,-0.08,0.08,0.018)
	for y in [-0.11,0.11]: _box(root,"GripMount",Vector3(0,y,0.045),Vector3(0.045,0.035,0.10),p[1])

static func _marker(root: Node3D, name: String, point: Vector3) -> void:
	var marker := Marker3D.new();marker.name=name;marker.position=point;root.add_child(marker)

static func _prism(root: Node3D, name: String, polygon: PackedVector2Array, depth: float, material: Material) -> void:
	var mesh := SurfaceTool.new();mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(polygon)
	for side in [-1.0,1.0]:
		for i in range(0,indices.size(),3):
			var order := [indices[i],indices[i+1],indices[i+2]] if side>0 else [indices[i+2],indices[i+1],indices[i]]
			for j in order: mesh.add_vertex(Vector3(polygon[j].x,polygon[j].y,side*depth*0.5))
	for i in polygon.size():
		var a:=polygon[i];var b:=polygon[(i+1)%polygon.size()]
		for v in [Vector3(a.x,a.y,-depth*0.5),Vector3(b.x,b.y,-depth*0.5),Vector3(b.x,b.y,depth*0.5),Vector3(a.x,a.y,-depth*0.5),Vector3(b.x,b.y,depth*0.5),Vector3(a.x,a.y,depth*0.5)]: mesh.add_vertex(v)
	mesh.generate_normals()
	var node:=MeshInstance3D.new();node.name=name;node.mesh=mesh.commit();node.material_override=material;root.add_child(node)
