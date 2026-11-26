extends "res://tests/qa_mantle_training_capture.gd"
## Diagnostic only. Tap the original final-pose signal; never write inputs or animation state.
var hooked := false
var meshes: Array[Dictionary] = []
var skin_meta: Array[Dictionary] = []
var sampled: Dictionary = {}
var mode := OS.get_environment("ARC_MANTLE_BAKE") == "1"

func xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func matrix(t: Transform3D) -> Array:
	return [xyz(t.basis.x),xyz(t.basis.y),xyz(t.basis.z),xyz(t.origin)]

func sample(n: int) -> void:
	if not hooked:
		hooked = true
		for instance in model.character.find_children("*","MeshInstance3D",true,false):
			if not instance.skin or not instance.is_visible_in_tree(): continue
			var bind_indices: Array = []
			var binds: Array = []
			for i in instance.skin.get_bind_count():
				var id: int = instance.skin.get_bind_bone(i)
				if id < 0: id = model.skeleton.find_bone(instance.skin.get_bind_name(i))
				bind_indices.append(id)
				binds.append(matrix(instance.skin.get_bind_pose(i)))
			var skinned_surfaces: Array[Dictionary] = []
			for i in instance.mesh.get_surface_count():
				var a: Array = instance.mesh.surface_get_arrays(i)
				if a[Mesh.ARRAY_WEIGHTS] == null: continue
				var verts: Array = []
				for v in a[Mesh.ARRAY_VERTEX]: verts.append(xyz(v))
				skinned_surfaces.append({"slot":i,"name":instance.mesh.surface_get_name(i),"vertices":verts,"indices":Array(a[Mesh.ARRAY_INDEX]),"bones":Array(a[Mesh.ARRAY_BONES]),"weights":Array(a[Mesh.ARRAY_WEIGHTS])})
			meshes.append({"node":instance,"surfaces":skinned_surfaces})
			skin_meta.append({"name":str(instance.name),"bindings":bind_indices,"bind_pose":binds,"surfaces":skinned_surfaces,"blend_shape_count":instance.get_blend_shape_count()})
		var names: Array = []
		for i in model.skeleton.get_bone_count():names.append(model.skeleton.get_bone_name(i))
		var f := FileAccess.open(shots+"/geometry.json",FileAccess.WRITE)
		f.store_string(JSON.stringify({"bones":names,"meshes":skin_meta,"engine":Engine.get_version_info().string,"driver":DisplayServer.get_name(),"bake":mode}))
		f.close()
		model.skeleton.skeleton_updated.connect(_probe)
	await super.sample(n)

func _probe() -> void:
	if entry < 0: return
	var k := tick_id-entry
	if k < 0 or k > 70:return
	if sampled.has(k):return
	sampled[k] = true
	var poses: Array = []
	for t in model._final_pose: poses.append(matrix(t))
	var baked: Array = []
	if mode and k >= 7 and k <= 31:
		for m in meshes:
			var inst: MeshInstance3D = m.node
			var result := inst.bake_mesh_from_current_skeleton_pose()
			var sdata: Array = []
			if result != null:
				for s in m.surfaces:
					var verts: Array = []
					for v in result.surface_get_arrays(s.slot)[Mesh.ARRAY_VERTEX]:verts.append(xyz(v))
					sdata.append(verts)
			baked.append(sdata)
	var h: Vector3 = model.get_final_bone_world("Head")
	var l: Vector3 = model.get_final_bone_world("hand_l")
	var file := FileAccess.open("%s/pose-%03d.json" % [shots,k],FileAccess.WRITE)
	file.store_string(JSON.stringify({"offset":k,"tick":tick_id,"engine_frame":Engine.get_process_frames(),"state":p.get_state_name(),"pos":xyz(p.global_position),"poses":poses,"final_xform":matrix(model._final_xf),"head_left":h.distance_to(l),"core_u":model._core_u,"plant_amount":model._core_w.duplicate(),"plant_contact":model.hand_contact.duplicate(),"plant_target":xyz(model._ik_t[0].global_position),"mesh_freeze_data":baked}))
	file.close()
