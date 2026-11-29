extends "res://tests/qa_mantle_menu_route.gd"
## Measures actual visible rigid shell surfaces on the final skeleton update.
var hooked := false
var shell: Node3D
var parts: Array[Dictionary] = []
var measured: Dictionary = {}

func xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func matrix(t: Transform3D) -> Array:
	return [xyz(t.basis.x), xyz(t.basis.y), xyz(t.basis.z), xyz(t.origin)]

func sample(n: int) -> void:
	if not hooked:
		hooked = true
		shell = model.skeleton.get_node_or_null("RobotShell")
		if shell == null or shell.hidden_source_count <= 0:
			push_error("Visible robot shell missing")
			quit(4)
			return
		var meta: Array = []
		for part in shell.parts:
			var mesh: MeshInstance3D = part.node
			var bone: String = model.skeleton.get_bone_name(part.bone)
			if not mesh.is_visible_in_tree() or not (bone in ["Head", "neck_01"] or bone.begins_with("lowerarm_") or bone.begins_with("hand_") or bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") or bone.begins_with("thumb") or bone.begins_with("pinky")):
				continue
			var surfaces: Array = []
			for i in mesh.mesh.get_surface_count():
				var a: Array = mesh.mesh.surface_get_arrays(i)
				var verts: Array = []
				for v in a[Mesh.ARRAY_VERTEX]: verts.append(xyz(v))
				var ids: Array = Array(a[Mesh.ARRAY_INDEX]) if a[Mesh.ARRAY_INDEX] != null else []
				surfaces.append({"vertices":verts, "indices":ids, "primitive":mesh.mesh.surface_get_primitive_type(i)})
			parts.append(part)
			meta.append({"name":str(mesh.name),"bone":bone,"surfaces":surfaces})
		var f := FileAccess.open(shots+"/geometry.json",FileAccess.WRITE)
		f.store_string(JSON.stringify({"parts":meta,"all_parts":shell.parts.size(),"hidden_skin":shell.hidden_source_count}))
		f.close()
		model.skeleton.skeleton_updated.connect(_probe_robot)
	await super.sample(n)

func _probe_robot() -> void:
	if entry < 0: return
	var k := tick_id-entry
	if k < 0 or k > 70 or measured.has(k): return
	measured[k] = true
	var xforms: Array = []
	var max_error := 0.0
	for part in parts:
		var x: Transform3D = model.skeleton.global_transform * model.skeleton.get_bone_global_pose(part.bone) * part.local
		var actual: Transform3D = part.node.global_transform
		for delta in [x.origin - actual.origin, x.basis.x - actual.basis.x, x.basis.y - actual.basis.y, x.basis.z - actual.basis.z]:
			max_error = maxf(max_error, delta.length())
		xforms.append(matrix(actual))
	var file := FileAccess.open("%s/pose-%03d.json" % [shots,k], FileAccess.WRITE)
	file.store_string(JSON.stringify({"offset":k,"tick":tick_id,"state":p.get_state_name(),"root":xyz(p.global_position),"xforms":xforms,"shell_model_delta_max":max_error,"core":model._core_u,"plant":model._core_w.duplicate(),"contact":model.hand_contact.duplicate(),"left_wrist":xyz(model.get_final_bone_world("hand_l")),"plant_target":xyz(model._ik_t[0].global_position)}))
	file.close()
