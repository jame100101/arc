class_name ArmorVisual
extends RefCounted
## Original procedural FIELD / ARC plate carrier, authored for the UBC male.
## All geometry is authored in skeleton REST coordinates (metres, front +Z).
## create_equipped attaches its returned root to the supplied Skeleton3D.
## Free that root to remove every attachment. create_pickup returns an unparented
## compact chest-up display model, bottom 0.02 m above the origin. No collision/gameplay here.

static func create_equipped(skeleton: Skeleton3D) -> Node3D:
	return create_slot_equipped(skeleton,"chest")

static func create_pickup() -> Node3D:
	return create_slot_pickup("chest")

static func slot_parts(slot: String) -> Dictionary:
	if slot == "chest": return {"spine_03":_part("spine_03"),"spine_02":_part("spine_02")}
	if slot == "shoulder_l": return {"upperarm_l":_part("upperarm_l")}
	if slot == "shoulder_r": return {"upperarm_r":_part("upperarm_r")}
	if slot in ["helmet","glove_l","glove_r"]:
		return preload("res://scripts/game/armor_upper_visual.gd").parts(slot)
	if slot in ["belt","legs","boots"]:
		return preload("res://scripts/game/armor_lower_visual.gd").parts(slot)
	return {}

static func create_slot_equipped(skeleton: Skeleton3D, slot: String) -> Node3D:
	var root := Node3D.new()
	root.name = "EquippedArmor_"+slot
	skeleton.add_child(root)
	var parts := slot_parts(slot)
	for bone in parts:
		var geometry: Node3D = parts[bone]
		var idx := skeleton.find_bone(bone)
		if idx < 0:
			push_error("ArmorVisual: missing bone "+str(bone))
			geometry.free()
			continue
		var attachment := BoneAttachment3D.new()
		attachment.name = "Armor_"+str(bone)
		attachment.use_external_skeleton = true
		attachment.external_skeleton = NodePath("../..")
		attachment.bone_name = bone
		root.add_child(attachment)
		attachment.add_child(geometry)
		geometry.transform = skeleton.get_bone_global_rest(idx).affine_inverse()
	return root

static func _geometry_bounds(node: Node3D, transform := Transform3D.IDENTITY) -> AABB:
	var result := AABB()
	var local := transform*node.transform
	if node is MeshInstance3D and node.mesh != null: result = local*node.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var box := _geometry_bounds(child,local)
			if box.size.length()>0.0: result = box if result.size.length()==0.0 else result.merge(box)
	return result

static func create_slot_pickup(slot: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ArmorPickup_"+slot
	var display := Node3D.new()
	root.add_child(display)
	var parts := slot_parts(slot)
	for bone in parts: display.add_child(parts[bone])
	var bounds := _geometry_bounds(display)
	var center := bounds.get_center()
	for child in display.get_children(): child.position -= center
	# Helmet upright. Other pieces rest face-up, with their actual mesh dimensions.
	if slot != "helmet": display.rotation.x = -PI/2.0
	bounds = _geometry_bounds(display)
	display.position.y = 0.02-bounds.position.y
	return root

static func _material(color: Color, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.64
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _part(bone: String) -> Node3D:
	var root := Node3D.new()
	root.name = "PlateGeometry"
	var shell := _material(Color("29464c"), 0.3)
	var edge := _material(Color("12252b"), 0.2)
	var textile := _material(Color("172229"))
	var accent := _material(Color("d09a55"), 0.45)
	var pale := _material(Color("9baea7"), 0.25)
	if bone == "spine_03":
		# Recessed armholes keep the rigid shell out of the biceps
		# envelope during a two-hand follow-through, without hiding armor.
		var shape := PackedVector2Array([Vector2(-0.105,1.475),Vector2(0.105,1.475),Vector2(0.125,1.405),Vector2(0.150,1.265),Vector2(0.115,1.235),Vector2(-0.115,1.235),Vector2(-0.150,1.265),Vector2(-0.125,1.405)])
		# Fit the breastplate to the actual chest (front skin peaks at
		# 0.120m), including its recessed armholes. The previous flat
		# 0.184m facets left a 6cm gap and occupied the biceps' motion.
		var front_shape:=shape.duplicate()
		for i in front_shape.size():
			# The folded abdomen reaches above the spine_03 pivot. End the
			# rigid breastplate at 1.345 m; the overlapping spine_02 lame
			# follows the lower torso instead of bridging that bending joint.
			if front_shape[i].y<1.35:front_shape[i].y=1.345
		# Preserve the curved lower rim midpoint.
		front_shape.insert(5,Vector2(0.0,1.345))
		# A short lower bevel clears the folded skin without moving the
		# entire breastplate forward into the arms' swing envelope.
		_panel(root, front_shape, 0.128, 0.022, 0.012, shell, edge, 0.90, 0.025)
		# Recess the rear sleeve-rim corners by 5 mm for the seated slide.
		# Retain the full back plate, bevel, materials and attachment bone.
		var back_shape := shape.duplicate()
		back_shape[2].x = 0.120
		back_shape[7].x = -0.120
		_panel(root, back_shape, -0.179, -0.027, 0.012, shell, edge, -0.27)
		# Two raised chest facets leave a dark center seam.
		for s in [-1.0,1.0]:
			var p := PackedVector2Array([Vector2(s*0.012,1.444),Vector2(s*0.092,1.444),Vector2(s*0.118,1.394),Vector2(s*0.122,1.345),Vector2(s*0.012,1.342)])
			_panel(root,p,0.150,0.006,0.007,shell,edge,0.90)
			_ribbon(root,PackedVector3Array([Vector3(s*0.105,1.452,0.151),Vector3(s*0.105,1.508,0.103),Vector3(s*0.105,1.549,0.025),Vector3(s*0.105,1.552,-0.065),Vector3(s*0.105,1.515,-0.148),Vector3(s*0.105,1.455,-0.194)]),Vector3.RIGHT,0.044,0.009,textile)
			# Buckle sits on the outer face of the front shoulder webbing,
			# not 40mm behind it inside the animated clavicle skin.
			_box(root,Vector3(s*0.105,1.452,0.160),Vector3(0.039,0.036,0.016),accent)
			# Underarm flexible side bands are narrow and inset from arm sockets.
			for y in [1.292,1.327]:
				_ribbon(root,PackedVector3Array([Vector3(s*0.145,y,0.136),Vector3(s*0.178,y,0.105),Vector3(s*0.195,y,0.035),Vector3(s*0.195,y,-0.065),Vector3(s*0.179,y,-0.139),Vector3(s*0.145,y,-0.181)]),Vector3.UP,0.025,0.009,textile)
			# Back service rails and restrained warm identifiers.
			_box(root,Vector3(s*0.104,1.355,-0.193),Vector3(0.024,0.15,0.017),edge)
			_box(root,Vector3(s*0.104,1.403,-0.205),Vector3(0.018,0.029,0.006),accent)
		# Back panel chamfered central module; visible from gameplay camera.
		_panel(root,PackedVector2Array([Vector2(-0.059,1.438),Vector2(0.059,1.438),Vector2(0.075,1.419),Vector2(0.075,1.305),Vector2(0.054,1.284),Vector2(-0.054,1.284),Vector2(-0.075,1.305),Vector2(-0.075,1.419)]),-0.213,-0.012,0.008,shell,edge,0.0)
		for y in [1.33,1.355,1.38]:
			_box(root,Vector3(0,y,-0.228),Vector3(0.086,0.008,0.006),edge)
		_box(root,Vector3(0,1.414,-0.229),Vector3(0.047,0.009,0.004),pale)
		_box(root,Vector3(0,1.414,0.157),Vector3(0.038,0.01,0.006),accent)
	elif bone == "spine_02":
		# Floating overlapping abdominal lame follows a lower spine joint.
		for z in [0.132,-0.146]:
			var s := 1.0 if z > 0 else -1.0
			# Extend only the front lame under the shortened breastplate.
			# The narrowed upper corners clear moving pauldrons; its forward
			# lip clears bent-chest skin in this lower-spine frame. The lower
			# rim, back lame and attachment bones retain their original fit.
			var top := 1.345 if z > 0 else 1.265
			_panel(root,PackedVector2Array([Vector2(-0.088 if z > 0 else -0.133,top),Vector2(0.088 if z > 0 else 0.133,top),Vector2(0.122,1.19),Vector2(0.093,1.173),Vector2(-0.093,1.173),Vector2(-0.122,1.19)]),z,s*0.017,0.008,shell,edge,s*0.25,0.0,0.072 if z > 0 else 0.0)
	else:
		var s := 1.0 if bone == "upperarm_l" else -1.0
		# Small rounded pauldron above the humerus; elbow remains wholly clear.
		_pauldron(root,Vector3(s*0.258,1.515,-0.062),shell,edge)
		_box(root,Vector3(s*0.258,1.573,-0.062),Vector3(0.046,0.008,0.065),edge)
		_box(root,Vector3(s*0.258,1.578,-0.062),Vector3(0.012,0.004,0.043),accent)
	return root

static func _box(root: Node3D, p: Vector3, size: Vector3, mat: Material) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = p
	root.add_child(instance)

## Convex polygon with an inset raised face, bevel rim, and shallow curved fit.
static func _panel(root: Node3D, outline: PackedVector2Array, z: float, depth: float, bevel: float, face: Material, rim: Material, curve: float, lower_flare: float = 0.0, upper_flare: float = 0.0) -> void:
	# Godot front-face winding is clockwise. Mirror-safe and back-face-safe.
	outline = outline.duplicate()
	var signed_area := 0.0
	for i in outline.size():
		var j := (i + 1) % outline.size()
		signed_area += outline[i].cross(outline[j])
	if (signed_area > 0.0) == (depth > 0.0):
		outline.reverse()
	var center := Vector2.ZERO
	for p in outline:
		center += p
	center /= outline.size()
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	for p in outline:
		outer.append(Vector3(p.x,p.y,z-curve*p.x*p.x+lower_flare*(1.0-smoothstep(1.33,1.38,p.y))+upper_flare*smoothstep(1.25,1.30,p.y)))
		var q := p.move_toward(center,bevel)
		inner.append(Vector3(q.x,q.y,z+depth-curve*q.x*q.x+lower_flare*(1.0-smoothstep(1.33,1.38,q.y))+upper_flare*smoothstep(1.25,1.30,q.y)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if absf(curve)>0.6:
		# A boundary fan flattened a curved shell straight through the chest.
		# An explicit raised center realizes the measured fitted surface.
		var center3:=Vector3(center.x,center.y,z+depth-curve*center.x*center.x+lower_flare*(1.0-smoothstep(1.33,1.38,center.y))+upper_flare*smoothstep(1.25,1.30,center.y))
		for i in inner.size():
			for v in [center3,inner[i],inner[(i+1)%inner.size()]]:st.add_vertex(v)
	else:
		for i in range(1,inner.size()-1):
			for v in [inner[0],inner[i],inner[i+1]]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var bevel_st := SurfaceTool.new()
	bevel_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outer.size():
		var j := (i+1)%outer.size()
		for v in [outer[i],outer[j],inner[j],outer[i],inner[j],inner[i]]:
			bevel_st.add_vertex(v)
	bevel_st.generate_normals()
	mesh = bevel_st.commit(mesh)
	mesh.surface_set_material(0,face)
	mesh.surface_set_material(1,rim)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	root.add_child(instance)

## Closed rectangular webbing follows an authored shoulder or rib contour.
static func _ribbon(root: Node3D, points: PackedVector3Array, width_axis: Vector3, width: float, thickness: float, mat: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var tangent := (points[mini(i+1,points.size()-1)] - points[maxi(i-1,0)]).normalized()
		var normal := tangent.cross(width_axis).normalized() * thickness * 0.5
		var lateral := width_axis * width * 0.5
		rings.append(PackedVector3Array([points[i]-lateral-normal,points[i]+lateral-normal,points[i]+lateral+normal,points[i]-lateral+normal]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rings.size()-1):
		for j in 4:
			var k := (j+1)%4
			for v in [rings[i][j],rings[i][k],rings[i+1][k],rings[i][j],rings[i+1][k],rings[i+1][j]]:
				st.add_vertex(v)
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = mat
	root.add_child(instance)

## Open shallow faceted shell, not a sphere wrapped around the entire joint.
static func _pauldron(root: Node3D, center: Vector3, shell: Material, edge: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for r in range(4):
		var ring := PackedVector3Array()
		var radius := float(r)/3.0
		for i in 10:
			var a := TAU*float(i)/10.0
			ring.append(center+Vector3(cos(a)*0.093*radius,0.058*(1.0-radius*radius),sin(a)*0.112*radius))
		rings.append(ring)
	for r in range(3):
		for i in 10:
			var j := (i+1)%10
			for v in [rings[r][i],rings[r+1][i],rings[r+1][j],rings[r][i],rings[r+1][j],rings[r][j]]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0,shell)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	root.add_child(instance)
	var trim := PackedVector3Array(rings[3])
	trim.append(trim[0])
	_ribbon(root,trim,Vector3.UP,0.013,0.009,edge)
