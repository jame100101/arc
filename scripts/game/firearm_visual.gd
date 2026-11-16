extends RefCounted
## Licensed Quaternius asset adapter: metres, +Z muzzle-forward, +Y up.
## Original geometry/materials preserved. See assets/licenses/Quaternius_Assault_Rifle_*.
## Compatibility reconstruction, 2026-11-09: the missing R8g adapter bytes
## could not be recovered. Retain the supplied R3 asset calibration rather
## than invent an undocumented mesh, scale, material or attachment change.
const SUPPORT_GRIP_REAR_OFFSET := 0.13
const REQUIRED_ATTACHMENTS := ["RightGrip", "LeftGrip", "Muzzle", "MagazineGrip", "StockContact", "Magazine"]
const RIFLE_SCENE: PackedScene = preload("res://assets/weapons/quaternius/quaternius_assault_rifle.glb")

static func build() -> Node3D:
	# Godot's glTF importer adds a scene wrapper around the authored asset root.
	var imported: Node3D = RIFLE_SCENE.instantiate() as Node3D
	var rifle := imported.get_node_or_null("QuaterniusAssaultRifle") as Node3D
	if rifle != null:
		imported.remove_child(rifle)
		imported.free()
	else:
		rifle = imported
	rifle.name = "ARC_RangeRifle"
	for marker_name in REQUIRED_ATTACHMENTS:
		assert(rifle.get_node_or_null(marker_name) is Node3D, "Rifle asset attachment missing: " + marker_name)
	# Anatomical UBC calibration: support the rear half of the existing
	# handguard (z=0.1904m), rather than pull the stock into the shoulder.
	# No vertex, material, pistol-grip marker or model scale is changed.
	(rifle.get_node("LeftGrip") as Node3D).position.z -= SUPPORT_GRIP_REAR_OFFSET
	_add_ads_optic(rifle)
	preload("res://scripts/game/rifle_detail.gd").build(rifle)
	return rifle

static func _add_ads_optic(rifle:Node3D) -> void:
	# Removable procedural optic. The original stylized rear block has no
	# aperture and puts its crest only 16mm above the stock comb. Retain the
	# original licensed mesh; a higher real aperture permits cheek clearance.
	var optic:=Node3D.new();optic.name="ADS_Optic";rifle.add_child(optic)
	var material:=StandardMaterial3D.new();material.albedo_color=Color("252b2d");material.roughness=0.6
	var mount:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(0.035,0.04,0.085)
	mount.mesh=box;mount.material_override=material;mount.position=Vector3(0,0.177,0.045);optic.add_child(mount)
	var vertices:=PackedVector3Array();var normals:=PackedVector3Array()
	# Open tube, including inner wall and annular rims, not a solid cylinder
	# blocking the sightline. Geometry is generated once at equip creation.
	for i in 24:
		var a:=TAU*i/24.0;var b:=TAU*(i+1)/24.0
		for wall in 4:
			var points:Array[Vector3]=[]
			if wall<2:
				var r:=0.024 if wall==0 else 0.018
				points=[Vector3(cos(a)*r,sin(a)*r,-0.025),Vector3(cos(b)*r,sin(b)*r,-0.025),Vector3(cos(b)*r,sin(b)*r,0.105),Vector3(cos(a)*r,sin(a)*r,0.105)]
				if wall==1:points.reverse()
			else:
				var z:=-0.025 if wall==2 else 0.105
				points=[Vector3(cos(a)*0.018,sin(a)*0.018,z),Vector3(cos(b)*0.018,sin(b)*0.018,z),Vector3(cos(b)*0.024,sin(b)*0.024,z),Vector3(cos(a)*0.024,sin(a)*0.024,z)]
				if wall==3:points.reverse()
			var normal:=(points[1]-points[0]).cross(points[2]-points[0]).normalized()
			for j in [0,1,2,0,2,3]:vertices.append(points[j]+Vector3(0,0.218,0));normals.append(normal)
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var tube:=MeshInstance3D.new();tube.name="OpenSightTube";tube.mesh=mesh;tube.material_override=material;optic.add_child(tube)
	for entry in [["SightRear",Vector3(0,0.218,-0.025)],["SightFront",Vector3(0,0.218,0.105)]]:
		var marker:=Marker3D.new();marker.name=entry[0];marker.position=entry[1];rifle.add_child(marker)
