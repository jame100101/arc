extends SceneTree
# Diagnostic only: actual Pine scene + capsule, independent of the campaign.
const Actor = preload("res://scripts/enemies/recon_actor.gd")
const Brain = preload("res://scripts/enemies/recon_brain.gd")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	change_scene_to_file("res://scenes/maps/pine_forest.tscn")
	await process_frame
	for i in range(120):
		await physics_frame
		if current_scene != null and current_scene.get("ready_for_play"): break
	if current_scene == null or not current_scene.get("ready_for_play"):
		quit(1)
		return
	var mission := current_scene as Node3D
	var anchor: Array[Vector2] = [Vector2(27,22), Vector2(29,22), Vector2(29,25), Vector2(27,25)]
	var points := PackedVector3Array()
	var visited := [false,false,false,false]
	for xy in anchor:
		var floor: Dictionary = mission.stage.sample_ground(Vector3(xy.x, 0, xy.y))
		if floor.is_empty():
			quit(1)
			return
		points.append(floor.position)
	var actor := Actor.new()
	actor.name = "ReconDiagnostic"
	var collision := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.height = 1.65
	cap.radius = 0.46
	collision.shape = cap
	collision.position.y = 0.83
	actor.add_child(collision)
	mission.add_child(actor)
	actor.position = points[0]+Vector3.UP*0.04
	if actor.configure(mission.get_node("Player"), points) != OK:
		quit(1)
		return
	var ever_non_patrol := false
	var valid_y := true
	for tick in range(1200):
		await physics_frame
		if actor.current_state() != Brain.State.PATROL:
			ever_non_patrol = true
		if actor.position.y < -0.7 or actor.position.y > 0.7:
			valid_y = false
		for i in points.size():
			if actor.position.distance_to(points[i]) < 0.55:
				visited[i] = true
		if not false in visited:
			break
	var ok := not false in visited and valid_y and not ever_non_patrol
	print("PINE_RECON_PATROL_PROBE ", JSON.stringify({"pass":ok,"visited":visited,"finite_floor_band":valid_y,"patrol_only":not ever_non_patrol,"loop_points":str(points),"last_point":str(actor.position)}))
	quit(0 if ok else 1)
