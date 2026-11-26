extends "res://scripts/enemies/pine_recon_guard.gd"
## Reuse the established game actor and damage interfaces in a new map.
## This is not a new behavior class for the three-enemy target.
const RIDGE_RADIUS := 12.0

func _inside(point: Vector3) -> bool:
	return Vector2(point.x, point.z).length_squared() <= RIDGE_RADIUS * RIDGE_RADIUS

enum Shell { STANDARD, SCOUT, GUARD }
var ridge_shell := Shell.STANDARD

func _make_visual() -> void:
	if ridge_shell == Shell.STANDARD:
		super._make_visual()
		return
	var guard := ridge_shell == Shell.GUARD
	var shell := _material(Color("687264") if guard else Color("899286"), 0.38, 0.65)
	var frame := _material(Color("2e3734"), 0.28, 0.76)
	var trim := _material(Color("a0997b"), 0.25, 0.72)
	_lens = _material(Color("b8dcd1"), 0.1, 0.28)
	_lens.emission_enabled = true
	# These are world meshes only. The inherited capsule and warning lens stay authoritative.
	_plate(0.33 if guard else 0.22, 0.24 if guard else 0.15, 0.51, 0.25,
		Vector3(0, 0.92, 0), shell)
	_plate(0.21 if guard else 0.16, 0.17 if guard else 0.13, 0.22, 0.22,
		Vector3(0, 0.60, 0), frame)
	# Bridge the neck seam without changing the inherited hit shape.
	_plate(0.065, 0.073, 0.108, 0.17, Vector3(0, 1.205, -0.008), frame)
	_plate(0.23 if guard else 0.14, 0.18 if guard else 0.12, 0.19, 0.24,
		Vector3(0, 1.33, -0.015), frame)
	_box(Vector3(0.30 if guard else 0.16, 0.06, 0.026), Vector3(0, 1.35, -0.147), _lens)
	if not guard:
		_plate(0.025, 0.035, 0.15, 0.61, Vector3(0.075, 1.455, 0.025), trim)
	for side in [-1.0, 1.0]:
		var leg: float = side * (0.19 if guard else 0.145)
		var arm: float = side * (0.32 if guard else 0.24)
		_plate(0.11 if guard else 0.065, 0.07 if guard else 0.052, 0.29, 0.21,
			Vector3(leg, 0.43, 0.025), shell)
		_plate(0.067, 0.063, 0.25, 0.21, Vector3(leg, 0.17, 0.02), frame)
		_plate(0.09, 0.105, 0.10, 0.29, Vector3(leg, 0.05, -0.035), frame)
		_plate(0.097 if guard else 0.035, 0.072 if guard else 0.032, 0.20,
			0.28 if guard else 0.12, Vector3(arm, 1.09 if guard else 0.99, 0), shell)
		_plate(0.065 if guard else 0.036, 0.045, 0.35, 0.13,
			Vector3(arm, 0.82 if guard else 0.75, -0.022), frame)

func _plate(top: float, bottom: float, height: float, depth: float, offset: Vector3, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.scale.z = depth / (2.0 * maxf(top, bottom))
	instance.material_override = mat
	instance.position = offset
	_body_visual.add_child(instance)
