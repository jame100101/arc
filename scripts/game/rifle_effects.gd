extends Node3D
## Bounded cosmetic cases. No damage/collision with player or targets.
const CASE_LIMIT:=24
const LIFE:=4.0
var cases:Array[Dictionary]=[]
var emitted:=0
var rng:=RandomNumberGenerator.new()
func _ready()->void:
	rng.randomize()
	var brass:=StandardMaterial3D.new();brass.albedo_color=Color("b99b56");brass.metallic=0.72;brass.roughness=0.30
	var case_mesh:=CylinderMesh.new();case_mesh.top_radius=0.0045;case_mesh.bottom_radius=0.005;case_mesh.height=0.035;case_mesh.radial_segments=10;case_mesh.rings=1
	var rim_mesh:=CylinderMesh.new();rim_mesh.top_radius=0.0056;rim_mesh.bottom_radius=0.0056;rim_mesh.height=0.002;rim_mesh.radial_segments=10
	for i in CASE_LIMIT:
		var body:=RigidBody3D.new();body.name="Case%02d"%i;body.mass=0.006;body.collision_layer=0;body.collision_mask=3;body.continuous_cd=true
		var physics:=PhysicsMaterial.new();physics.bounce=0.28;physics.friction=0.5;body.physics_material_override=physics
		var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new();capsule.radius=0.005;capsule.height=0.035;shape.shape=capsule;body.add_child(shape)
		var mesh:=MeshInstance3D.new();mesh.mesh=case_mesh;mesh.material_override=brass;body.add_child(mesh)
		var rim:=MeshInstance3D.new();rim.mesh=rim_mesh;rim.material_override=brass;rim.position.y=-0.017;body.add_child(rim)
		add_child(body);body.freeze=true;body.visible=false;shape.disabled=true
		cases.append({"body":body,"shape":shape,"age":LIFE})
func eject_case(port:Transform3D,inherited_velocity:Vector3)->void:
	if cases.is_empty():return
	var item:Dictionary=cases[emitted%CASE_LIMIT];emitted+=1
	var body:RigidBody3D=item.body
	body.freeze=true;body.global_transform=port;body.visible=true
	item.shape.disabled=false;item.age=0.0
	# Authored +Z forward: firing-hand/ejection side is -X.
	body.freeze=false;body.sleeping=false
	body.linear_velocity=port.basis*Vector3(-rng.randf_range(1.7,2.2),rng.randf_range(0.8,1.3),rng.randf_range(-0.7,-0.2))+inherited_velocity
	body.angular_velocity=port.basis*Vector3(rng.randf_range(12.0,22.0),rng.randf_range(7.0,14.0),rng.randf_range(-20.0,-10.0))
func _physics_process(delta:float)->void:
	for item in cases:
		if item.age>=LIFE:continue
		item.age+=delta
		if item.age>=LIFE:
			item.body.freeze=true;item.body.visible=false;item.shape.disabled=true
func clear()->void:
	for item in cases:
		item.age=LIFE;item.body.freeze=true;item.body.visible=false;item.shape.disabled=true
func active_cases()->int:
	var count:=0
	for item in cases:
		if item.age<LIFE:count+=1
	return count
