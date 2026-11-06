class_name ArmorLowerVisual
extends RefCounted
## Original FIELD / ARC lower armor for the measured UBC male (metres, front +Z).
## parts() returns UNPARENTED geometry roots in Skeleton3D REST coordinates.
## Mount each root below its named BoneAttachment3D with inverse global rest.
## Pelvis: (0,.9491,-.043); hips: (+/-.114305,.9712,-.036);
## knees: (+/-.114305,.5424,-.0361); ankles: (+/-.114305,.0865,-.0875).
## No armor crosses a knee. Boot cuffs, rear feet and toes articulate separately.

static func parts(slot: String) -> Dictionary:
	var result := {}
	if slot == "belt":
		result["pelvis"] = _belt()
	elif slot == "legs":
		for suffix in ["l", "r"]:
			var side := 1.0 if suffix == "l" else -1.0
			result["thigh_" + suffix] = _leg(side, true)
			result["calf_" + suffix] = _leg(side, false)
	elif slot == "boots":
		for suffix in ["l", "r"]:
			var side := 1.0 if suffix == "l" else -1.0
			result["foot_" + suffix] = _boot(side, false)
			result["ball_" + suffix] = _boot(side, true)
			result["calf_" + suffix] = _ankle(side)
	for bone in result:
		_compact(result[bone])
	return result

static func _mat(color: String, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.metallic = metallic
	material.roughness = 0.64
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func _belt() -> Node3D:
	var root := Node3D.new()
	root.name = "SegmentedPelvisBelt"
	var shell := _mat("29464c", 0.3)
	var edge := _mat("12252b", 0.2)
	var textile := _mat("172229")
	var accent := _mat("d09a55", 0.45)
	# Measured waist at y=1.06: x +/- .155, z -.123 .. .107.
	# Segmented belt follows that ellipse, without a rigid crotch flap.
	_sector(root, 0.0, [Vector4(1.028, .174, .139, -.011), Vector4(1.092, .169, .132, -.011)], -PI, PI, 28, textile)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var start := a - 0.224
		var finish := a + 0.224
		_sector(root, 0.0, [Vector4(1.031, .179, .143, -.011), Vector4(1.086, .173, .138, -.011)], start, finish, 3, edge)
		_sector(root, 0.0, [Vector4(1.039, .183, .147, -.011), Vector4(1.078, .178, .142, -.011)], start + .035, finish - .035, 3, shell)
	# Front clasp and a smaller rear service tab.
	_panel(root, PackedVector3Array([Vector3(-.036,1.087,.139),Vector3(.036,1.087,.139),Vector3(.043,1.076,.139),Vector3(.043,1.042,.144),Vector3(.031,1.031,.144),Vector3(-.031,1.031,.144),Vector3(-.043,1.042,.144),Vector3(-.043,1.076,.139)]), Vector3(0,0,.011), .006, edge, shell)
	_box(root, Vector3(0,1.060,.160), Vector3(.036,.011,.005), accent)
	_box(root, Vector3(0,1.059,-.165), Vector3(.033,.029,.008), edge)
	_box(root, Vector3(0,1.064,-.171), Vector3(.019,.006,.004), accent)
	return root

static func _leg(side: float, upper: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "ThighShell" if upper else "CalfShell"
	var shell := _mat("29464c", 0.3)
	var edge := _mat("12252b", 0.2)
	var textile := _mat("172229")
	var accent := _mat("d09a55", 0.45)
	var pale := _mat("9baea7", 0.25)
	var cx := side * .119
	var rows: Array[Vector4]
	if upper:
		# Actual thigh profile: x=.013..195 and z=-.131..074 at y=.70..80.
		# Upper and lower bevels terminate well before the hip and knee pivots.
		rows = [Vector4(.903,.087,.117,-.025),Vector4(.876,.101,.121,-.025),Vector4(.763,.101,.115,-.028),Vector4(.645,.080,.100,-.037),Vector4(.608,.064,.089,-.039)]
	else:
		# Actual calf max width .130; center z trends from -.074 to -.088.
		cx = side * .126
		rows = [Vector4(.478,.058,.086,-.074),Vector4(.455,.074,.094,-.075),Vector4(.355,.076,.092,-.081),Vector4(.252,.054,.071,-.086),Vector4(.208,.041,.060,-.088)]
	# Dark backing plus two angular front facets with a narrow center seam.
	_sector(root, cx, rows, -1.35, 1.35, 8, edge)
	var raised: Array[Vector4] = []
	for i in rows.size():
		var row := rows[i]
		row.x += -.009 if i == 0 else (.009 if i == rows.size()-1 else 0.0)
		row.y += .003
		row.z += .007
		raised.append(row)
	_sector(root, cx, raised, -1.25, -.055, 4, shell)
	_sector(root, cx, raised, .055, 1.25, 4, shell)
	# Independent outer rear panel leaves the soft inner/back seam visible.
	var outer_start := 1.47 if side > 0.0 else -2.95
	var outer_end := 2.95 if side > 0.0 else -1.47
	var rear_rows := rows.duplicate()
	rear_rows[0].x -= .018
	rear_rows[rear_rows.size()-1].x += .016
	_sector(root, cx, rear_rows, outer_start, outer_end, 5, edge)
	var rear_face: Array[Vector4] = []
	for i in rear_rows.size():
		var r: Vector4 = rear_rows[i]
		r.x += -.008 if i == 0 else (.008 if i == rear_rows.size()-1 else 0.0)
		r.y += .005
		r.z += .006
		rear_face.append(r)
	_sector(root, cx, rear_face, outer_start+.10, outer_end-.10, 4, shell)
	# Narrow circumference straps hold the plates without blocking articulation.
	for row_index in [1, rows.size()-2]:
		var row: Vector4 = rows[row_index]
		_sector(root, cx, [Vector4(row.x-.008,row.y+.008,row.z+.012,row.w),Vector4(row.x+.008,row.y+.008,row.z+.012,row.w)], -PI, PI, 18, textile)
		var theta := side * 1.07
		var clasp := Vector3(cx+sin(theta)*(row.y+.010),row.x,row.w+cos(theta)*(row.z+.014))
		var latch := _box(root, clasp, Vector3(.022,.020,.009), edge)
		latch.rotation.y = theta
		var marker := _box(root, clasp+Vector3(sin(theta),0,cos(theta))*.006, Vector3(.011,.006,.004), accent)
		marker.rotation.y = theta
	# Rear identifiers remain legible from the gameplay camera.
	var tag_row: Vector4 = rows[1]
	var tag_angle := side * 2.55
	var tag_pos := Vector3(cx+sin(tag_angle)*(tag_row.y+.012),tag_row.x-.032,tag_row.w+cos(tag_angle)*(tag_row.z+.014))
	var rear_tag := _box(root,tag_pos,Vector3(.020,.009,.005),pale)
	rear_tag.rotation.y = tag_angle
	return root

static func _ankle(side: float) -> Node3D:
	var root := Node3D.new()
	root.name = "ArticulatedAnkleCuff"
	# This belongs to calf, not foot, so ankle dorsiflexion cannot lever it into shin.
	var cx := side*.124
	_sector(root,cx,[Vector4(.112,.049,.061,-.085),Vector4(.170,.045,.058,-.087)],-PI,PI,14,_mat("172229"))
	_sector(root,cx,[Vector4(.132,.052,.064,-.086),Vector4(.164,.049,.061,-.087)],-1.24,1.24,6,_mat("29464c",.3))
	for y in [.121,.171]:
		_sector(root,cx,[Vector4(y-.005,.051,.063,-.087),Vector4(y+.005,.051,.063,-.087)],-PI,PI,14,_mat("12252b",.2))
	return root

static func _boot(side: float, toe: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "ArticulatedToeCap" if toe else "HeelAndInstep"
	var shell := _mat("29464c", .3)
	var edge := _mat("12252b", .2)
	var textile := _mat("172229")
	var accent := _mat("d09a55", .45)
	# Actual foot spans y=-.0095..146, z=-.1416..1280; toe widths are asymmetric.
	# z/.0547 is the verified ball pivot. The 4 mm seam allows toe flexion.
	var rows: Array[Vector4]
	if toe:
		rows = [Vector4(.051,.132,.063,.061),Vector4(.105,.128,.059,.049),Vector4(.140,.119,.040,.034)]
	else:
		rows = [Vector4(-.153,.122,.040,.082),Vector4(-.118,.123,.050,.109),Vector4(-.057,.126,.054,.125),Vector4(.005,.132,.061,.091),Vector4(.047,.132,.063,.062)]
	var rings: Array[PackedVector3Array] = []
	for row in rows:
		var x := side*row.y
		var w := row.z
		var roof := row.w
		# Eight-point bevelled boot cross-section (x/y), lofted along z.
		rings.append(PackedVector3Array([Vector3(x-w*.72,-.008,row.x),Vector3(x-w,.006,row.x),Vector3(x-w,roof-.018,row.x),Vector3(x-w*.65,roof,row.x),Vector3(x+w*.65,roof,row.x),Vector3(x+w,roof-.018,row.x),Vector3(x+w,.006,row.x),Vector3(x+w*.72,-.008,row.x)]))
	_loft(root,rings,shell,true)
	var soles: Array[PackedVector3Array] = []
	for index in rows.size():
		var row: Vector4 = rows[index]
		row.x += -.0015 if index == 0 else (.0015 if index == rows.size()-1 else 0.0)
		var x := side*row.y
		var w := row.z+.003
		soles.append(PackedVector3Array([Vector3(x-w,-.015,row.x),Vector3(x-w,.008,row.x),Vector3(x+w,.008,row.x),Vector3(x+w,-.015,row.x)]))
	_loft(root,soles,edge,true)
	if toe:
		# Broad reinforced toe lip, with a restrained top index stripe.
		_box(root,Vector3(side*.128,.055,.074),Vector3(.063,.006,.010),textile)
	else:
		# Two raised instep straps stop before the flexible toe seam.
		for data in [[-.030,.116],[.015,.085]]:
			var band := _box(root,Vector3(side*.130,data[1],data[0]),Vector3(.087,.011,.018),textile)
			band.rotation.x = .38
		_box(root,Vector3(side*.130,.123,-.030),Vector3(.024,.009,.010),accent)
		_box(root,Vector3(side*.122,.060,-.157),Vector3(.030,.020,.008),edge)
		_box(root,Vector3(side*.122,.061,-.162),Vector3(.016,.006,.004),accent)
	return root

## Elliptical, faceted shell strip. Row=(height, x radius, z radius, z center).
static func _sector(root: Node3D, cx: float, rows: Array[Vector4], a0: float, a1: float, segments: int, material: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	for row in rows:
		var ring := PackedVector3Array()
		for i in segments+1:
			var angle := lerpf(a0,a1,float(i)/segments)
			ring.append(Vector3(cx+sin(angle)*row.y,row.x,row.w+cos(angle)*row.z))
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size()-1:
		for i in segments:
			var vertices := [rings[r][i],rings[r+1][i],rings[r+1][i+1],rings[r][i],rings[r+1][i+1],rings[r][i+1]]
			# Godot front-face winding is clockwise. Handle ascending belt and
			# descending leg profiles with the same outward-normal convention.
			if rows[r+1].x < rows[r].x: vertices.reverse()
			for vertex in vertices:
				st.add_vertex(vertex)
	_add_mesh(root,st,material)

static func _loft(root: Node3D, rings: Array[PackedVector3Array], material: Material, caps: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings.size()-1:
		for i in rings[r].size():
			var j := (i+1)%rings[r].size()
			for vertex in [rings[r][i],rings[r+1][j],rings[r+1][i],rings[r][i],rings[r][j],rings[r+1][j]]:
				st.add_vertex(vertex)
	if caps:
		# Hard end caps avoid smoothing an apparently hollow toe into side faces.
		st.set_smooth_group(-1)
		for r in [0,rings.size()-1]:
			var points: PackedVector3Array = rings[r]
			for i in range(1,points.size()-1):
				for vertex in [points[0],points[i+1],points[i]] if r == 0 else [points[0],points[i],points[i+1]]:
					st.add_vertex(vertex)
	_add_mesh(root,st,material)

static func _panel(root: Node3D, outline: PackedVector3Array, lift: Vector3, bevel: float, face: Material, rim: Material) -> void:
	var center := Vector3.ZERO
	for point in outline: center += point
	center /= outline.size()
	var inner := PackedVector3Array()
	for point in outline: inner.append(point.move_toward(center,bevel)+lift)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,inner.size()-1):
		for vertex in [inner[0],inner[i],inner[i+1]]: st.add_vertex(vertex)
	_add_mesh(root,st,face)
	_loft(root,[outline,inner],rim,false)

static func _box(root: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	root.add_child(instance)
	return instance

static func _add_mesh(root: Node3D, st: SurfaceTool, material: Material) -> void:
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	root.add_child(instance)

## Bake details together per material and per bone, keeping the articulated parts
## cheap to render without changing the rest-space API or their independent motion.
static func _compact(root: Node3D) -> void:
	var batches := {}
	for child in root.get_children():
		var instance := child as MeshInstance3D
		if not instance: continue
		var material := instance.material_override as StandardMaterial3D
		var key := material.albedo_color.to_html() + ":" + str(material.metallic)
		if not batches.has(key):
			var builder := SurfaceTool.new()
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
			batches[key] = [builder, material]
		var st: SurfaceTool = batches[key][0]
		for surface in instance.mesh.get_surface_count():
			var source := SurfaceTool.new()
			source.create_from(instance.mesh,surface)
			# Primitive boxes are indexed while authored shell meshes are not.
			# Normalize both before appending or indexed details hide earlier faces.
			source.deindex()
			st.append_from(source.commit(),0,instance.transform)
		instance.free()
	var combined := ArrayMesh.new()
	for batch in batches.values():
		var st: SurfaceTool = batch[0]
		st.set_material(batch[1])
		st.commit(combined)
	var merged := MeshInstance3D.new()
	merged.name = "BatchedArmorGeometry"
	merged.mesh = combined
	root.add_child(merged)
