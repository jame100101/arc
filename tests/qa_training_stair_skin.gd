extends "res://tests/qa_training_stairs.gd"
var hooked:=false
var skinned: MeshInstance3D
var surface:=1

func matrix(t:Transform3D)->Array:
	return [xyz(t.basis.x),xyz(t.basis.y),xyz(t.basis.z),xyz(t.origin)]

func step(n:=1) -> void:
	if not hooked:
		hooked=true
		for m in animator.character.find_children("*","MeshInstance3D",true,false):
			if m.name=="SuperHero_Male" and m.skin and m.is_visible_in_tree():
				skinned=m
				break
		var a: Array=skinned.mesh.surface_get_arrays(surface)
		var vertices: Array=[]
		for v in a[Mesh.ARRAY_VERTEX]:vertices.append(xyz(v))
		var ids: Array=[]
		var binds: Array=[]
		var names: Array=[]
		for i in animator.skeleton.get_bone_count():names.append(animator.skeleton.get_bone_name(i))
		for i in skinned.skin.get_bind_count():
			var id:=skinned.skin.get_bind_bone(i)
			if id<0:id=animator.skeleton.find_bone(skinned.skin.get_bind_name(i))
			ids.append(id)
			binds.append(matrix(skinned.skin.get_bind_pose(i)))
		var f:=FileAccess.open(output+"-skin.json",FileAccess.WRITE)
		f.store_string(JSON.stringify({"vertices":vertices,"bones":Array(a[Mesh.ARRAY_BONES]),"weights":Array(a[Mesh.ARRAY_WEIGHTS]),"binds":binds,"ids":ids,"names":names}))
		f.close()
		animator.skeleton.skeleton_updated.connect(_pose)
	await super.step(n)

func _pose() -> void:
	if count<=0 or section=="setup":return
	var f:=FileAccess.open("%s-pose-%04d.json"%[output,count-1],FileAccess.WRITE)
	var p: Array=[]
	for t in animator._final_pose:p.append(matrix(t))
	f.store_string(JSON.stringify({"poses":p,"xf":matrix(animator._final_xf)}))
	f.close()
