extends "res://tools/campaign/capture_cloud_m6_ridge.gd"

var portraits: Dictionary = {}
func _fire_at(guard: Node3D) -> bool:
	var wave := str(_state().wave)
	if not portraits.has(wave):
		var rig: CameraRig = player.get_node("CameraRig")
		var camera := rig.get_camera()
		for i in 18:
			var direction := (guard.global_position + Vector3.UP * 0.94 - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-direction.x,-direction.z)-rig.yaw,-PI,PI),-0.28,0.28),
				clampf(asin(direction.y)-rig.pitch,-0.22,0.22))
			await ticks()
		var collider: CollisionShape3D = guard.get_child(0)
		var shape := collider.shape as CapsuleShape3D
		var point := guard.global_position + Vector3.UP * 0.94
		portraits[wave] = {"pose": str(guard.global_transform),"camera":str(camera.global_transform),
			"pixel":str(camera.unproject_position(point)),"capsule":[shape.radius,shape.height,str(collider.position)],
			"hp":guard.get("_health"),"layer":guard.collision_layer,"mask":guard.collision_mask}
		check(root.get_visible_rect().has_point(camera.unproject_position(point)) and not camera.is_position_behind(point),
			"actual living wave "+wave+" in ordinary shoulder frame")
		if rendered:
			RenderingServer.force_draw()
			var img := root.get_texture().get_image()
			check(img != null and img.save_png(output.get_base_dir().path_join("wave-"+wave+".png")) == OK,
				"actual living wave shoulder image")
	_report_portraits()
	return await super._fire_at(guard)

func _report_portraits() -> void:
	var file := FileAccess.open(output.get_base_dir().path_join("poses.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(portraits,"  "))
	file.close()
