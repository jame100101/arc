extends "res://tests/test_normal_sortie.gd"
## Visual-only fixture after the ordinary sketch encounter. No relocation of
## the physical actor, no altered terrain, no live player-camera claim.
var sampled := []
func check(condition: bool, description: String, detail: Dictionary={}) -> bool:
	var ok:=super.check(condition, description, detail)
	if ok and description.begins_with("raw LMB fired actual rifle rays"):
		_stress()
	return ok

func _stress() -> void:
	var guard: Node3D=mission.recon_guard
	var body: Node3D=guard.get("_body_visual")
	var shell: Node3D=guard.get("_shell")
	var animation: AnimationPlayer=guard.get("_visual_clips")
	var pos := guard.global_position
	var body_saved := body.global_transform
	var actor_saved := guard.global_transform
	var sample: Callable=mission.stage.sample_ground
	var slope: Dictionary={}
	for x in range(-12, 13):
		for z in range(-12,13):
			var candidate: Dictionary=sample.call(pos + Vector3(x,0,z))
			if candidate.is_empty(): continue
			var slope_normal:Vector3=candidate.normal
			if slope.is_empty() or absf(slope_normal.y-0.91) < absf(float(slope.normal.y)-0.91):
				slope=candidate
	if not super.check(not slope.is_empty() and slope.normal.y<0.97,"actual nearby terrain slope found"):
		return
	for site: Dictionary in [sample.call(pos),slope]:
		for k in 3:
			var heading:=Basis(Vector3.UP,float(k)*2.03)
			body.global_transform=Transform3D(heading*Basis(Vector3.RIGHT,-1.25),
				site.position+Vector3.UP*.25+heading*Vector3(0,0,.72))
			animation.play("walk")
			animation.seek(0.18 + float(k)*0.37,true)
			animation.pause()
			shell.sync()
			var before:=_floor_probe(shell, sample)
			var t:=Time.get_ticks_usec()
			guard.call("_ground_defeated_shell")
			var us:=Time.get_ticks_usec()-t
			var after:=_floor_probe(shell, sample)
			sampled.append({"site":str(site.position),"normal":str(site.normal),"pose":k,"time_us":us,"before":before,"after":after})
			print("GROUND_POSE|",JSON.stringify(sampled.back()))
			super.check(is_finite(after) and after>=-0.012 and after<=0.045,
				"cosmetic shell meets terrain across phases and headings", sampled.back())
	body.global_transform=body_saved
	super.check(guard.global_transform==actor_saved, "fixture and correction never moved the actor root")

func _floor_probe(shell: Node3D, sample: Callable) -> float:
	var buckets: Dictionary={}
	for part in shell.parts:
		var node := part.node as MeshInstance3D
		var xf:=node.global_transform
		for i in node.mesh.get_surface_count():
			var vertices: PackedVector3Array=node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in vertices:
				var w:=xf*v
				var cell:=Vector2i(floori(w.x/.04),floori(w.z/.04))
				if not buckets.has(cell) or w.y<buckets[cell].y: buckets[cell]=w
	var gap:=INF
	for w: Vector3 in buckets.values():
		var ground: Dictionary=sample.call(w)
		if not ground.is_empty(): gap=minf(gap, w.y-ground.position.y)
	return gap

