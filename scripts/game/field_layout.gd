extends Node3D
## All collision surfaces remain honest whitebox geometry, measured in meters.
var white := material(Color(0.72, 0.74, 0.73))
var pale := material(Color(0.84, 0.85, 0.82))
var dark := material(Color(0.28, 0.32, 0.33))
var ground := material(Color(0.47, 0.50, 0.49))
var accent := material(Color(0.78, 0.65, 0.39))

func material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.94
	return m

func box(label: String, pos: Vector3, size: Vector3, mat: Material, solid := true) -> Node3D:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.name = label
	body.position = pos
	if solid:
		body.collision_layer = 1
		body.collision_mask = 0
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = mat
	body.add_child(mesh)
	if solid:
		var collision := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = size
		collision.shape = volume
		body.add_child(collision)
	add_child(body)
	return body

func sign_text(text: String, pos: Vector3, size := 40) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.012
	label.modulate = Color(0.91, 0.92, 0.87)
	label.outline_size = 0
	add_child(label)

func build(mission: Node3D) -> void:
	box("Foundation", Vector3(0, -0.3, -6), Vector3(30, 0.6, 46), ground)
	# Tall perimeter and freight wall actually contain the mission. No invisible walls.
	box("WestBoundary", Vector3(-15, 3, -6), Vector3(0.5, 6, 46), white)
	box("EastBoundary", Vector3(15, 3, -6), Vector3(0.5, 6, 46), white)
	box("RearBoundary", Vector3(0, 3, 17), Vector3(30, 6, 0.5), white)
	box("NorthBoundary", Vector3(0, 3, -29), Vector3(30, 6, 0.5), white)
	box("GateWest", Vector3(-9, 3, -19), Vector3(12, 6, 0.6), white)
	box("GateEast", Vector3(9, 3, -19), Vector3(12, 6, 0.6), white)
	box("GateHeader", Vector3(0, 5, -19), Vector3(6, 2, 0.6), white)
	mission._door = box("FreightGate", Vector3(0, 1.9, -19), Vector3(6, 3.8, 0.45), dark)
	sign_text("04 / FREIGHT", Vector3(0, 4.65, -18.65), 48)
	# A clear central lane. Cover islands flank it rather than cluttering the camera.
	box("WestServiceBlock", Vector3(-10, 1.75, 0), Vector3(5, 3.5, 10), white)
	box("WestLowWall", Vector3(-4.7, 0.5, 0), Vector3(5, 1, 0.5), pale)
	box("EastLowWall", Vector3(7.7, 0.55, 5), Vector3(6, 1.1, 0.5), pale)
	box("ServicePlatform", Vector3(7.5, 0.75, -6), Vector3(7, 1.5, 6), pale)
	# Six honest 25 cm steps, an optional 1.5 m mantle front and broad side ramp.
	for i in range(6):
		var h := (i + 1) * 0.25
		box("AccessStep%d" % i, Vector3(5.4, h / 2, -0.25 - i * 0.5), Vector3(2.8, h, 0.5), white)
	var ramp := box("ServiceRamp", Vector3(11.9, 0.67, -5.2), Vector3(2.5, 0.25, 7), white)
	ramp.rotation.x = deg_to_rad(12.0)
	box("BatteryPlinth", Vector3(-5.5, 0.5, -11), Vector3(2, 1, 1.8), white)
	box("ConsolePlinth", Vector3(4.5, 0.65, -16), Vector3(1.4, 1.3, 1), dark)
	# Fine lane markings and identifiers, not ornamental assets.
	for z in [10, 7, 4, 1, -2, -5, -8, -11, -14]:
		box("Lane%d" % z, Vector3(0, 0.006, z), Vector3(0.09, 0.012, 1.0), pale, false)
	for x in [-2.7, 2.7]:
		box("ExitEdge", Vector3(x, 0.012, -24), Vector3(0.08, 0.02, 5.5), pale, false)
	var exit_pad := box("ExtractionPad", Vector3(0, 0.009, -24), Vector3(4.8, 0.016, 4.8), material(Color(0.38, 0.41, 0.41)), false)
	mission._exit_ring = exit_pad.get_child(0)
	sign_text("EXTRACTION / 04", Vector3(0, 2.5, -28.65), 46)
	add_target(mission, "supply_a", "supply", "Search supply case", Vector3(-5.3, 0.55, 4.0))
	add_target(mission, "supply_b", "supply", "Search supply case", Vector3(7.0, 2.05, -6.0))
	add_target(mission, "battery", "battery", "Recover power cell", Vector3(-5.5, 1.35, -11.0))
	add_target(mission, "console", "console", "Install cell & open gate", Vector3(4.5, 1.5, -15.8))
	# Familiar pushable crate, uses the existing props collision layer and mass path.
	var crate := RigidBody3D.new()
	crate.name = "PushCrate"
	crate.position = Vector3(-2.8, 0.51, 7)
	crate.mass = 25
	crate.collision_layer = 2
	crate.collision_mask = 7
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	mesh.mesh = cube
	mesh.material_override = white
	crate.add_child(mesh)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	cs.shape = shape
	crate.add_child(cs)
	add_child(crate)
	mission._push_crate = crate

func add_target(mission: Node3D, id: String, kind: String, label: String, pos: Vector3) -> void:
	var size := Vector3(1.1, 0.65, 0.75) if kind == "supply" else Vector3(0.48, 0.6, 0.48)
	var body := box(id, pos, size, dark)
	var band := box(id + "_stripe", pos + Vector3(0, size.y / 2 + 0.012, 0), Vector3(size.x * 0.75, 0.02, size.z * 0.7), material(Color(0.78, 0.65, 0.39)), false)
	# Reparent visible detail under the case mesh, preserving world placement for hide/reset.
	band.reparent(body.get_child(0), true)
	var lid: Node3D = null
	if kind == "supply":
		lid = Node3D.new()
		lid.name = id + "_lid"
		add_child(lid)
		lid.position = pos + Vector3(0, size.y / 2 + 0.035, -size.z / 2)
		var lid_mesh := box(id + "_lid_mesh", pos + Vector3.UP * (size.y / 2 + 0.035), Vector3(size.x, 0.06, size.z), pale, false)
		lid_mesh.reparent(lid, true)
		band.reparent(lid_mesh, true)
	mission._targets.append({"id": id, "kind": kind, "label": label, "point": pos + Vector3.UP * size.y * 0.4,
		"body": body, "visual": body.get_child(0), "taken": false, "lid": lid, "indicator": band})
