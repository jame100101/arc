extends RefCounted
## Original fictional field projector shell, fitted to the existing game sockets.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "PulseProjectorShell"
	var steel := _material(Color("#3b555c"))
	var shell := _material(Color("#b1c5c8"))
	var ceramic := _material(Color("#1c3338"))
	var core := _material(Color("#6ec9f1"), true)
	_box(root, Vector3(0,0.119,0.05), Vector3(0.083,0.084,0.39), steel)
	_box(root, Vector3(0,0.083,-0.18), Vector3(0.055,0.039,0.24), ceramic)
	var grip := _box(root, Vector3(0,0.025,-0.023), Vector3(0.039,0.10,0.065), ceramic)
	grip.rotation.x = -0.23
	_box(root, Vector3(0,0.067,0.185), Vector3(0.061,0.033,0.14), ceramic)
	for side: float in [-1.0,1.0]:
		var arm := _box(root, Vector3(side*0.083,0.124,0.277), Vector3(0.045,0.059,0.29), shell)
		arm.rotation.y = -side*0.12
		_box(root, Vector3(side*0.069,0.129,0.30), Vector3(0.015,0.025,0.20), core)
		_box(root, Vector3(side*0.037,0.15,0.0), Vector3(0.025,0.026,0.11), shell)
	var emitter := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.026; ring.outer_radius = 0.042; ring.rings = 12; ring.ring_segments = 6
	emitter.mesh = ring; emitter.material_override = core
	emitter.rotation.x = PI * 0.5; emitter.position = Vector3(0,0.128,0.413)
	root.add_child(emitter)
	return root

static func _material(color: Color, emissive := false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color; result.roughness = 0.61
	result.emission_enabled = emissive; result.emission = color; result.emission_energy_multiplier = 0.55
	return result

static func _box(parent: Node3D, at: Vector3, size: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new(); mesh.size = size; node.mesh = mesh
	node.material_override = material; node.position = at; parent.add_child(node)
	return node
