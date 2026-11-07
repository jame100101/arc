extends SceneTree
const Grip = preload("res://scripts/player/melee_grip_anatomy.gd")
var checks := 0
func _initialize(): run.call_deferred()
func check(ok: bool, message: String):
	assert(ok, message)
	checks += 1
func run():
	var scene:Node3D = load("res://assets/characters/ubc_male/ubc_male.scn").instantiate()
	root.add_child(scene)
	var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	for side in ["l", "r"]:
		var anatomy := Grip.profile(sk, side)
		var source: Basis = anatomy.source_frame
		check(absf(source.determinant() - 1.0) < 0.00001, "Source must be a rotation, not mirrored skin")
		check((anatomy.index_base_local as Vector3).dot(anatomy.indexward) > (anatomy.pinky_base_local as Vector3).dot(anatomy.indexward), "Indexward has wrong sign")
		check((anatomy.thumb_base_local as Vector3).dot(anatomy.indexward) > 0.0, "Shaft exits opposite thumb side")
		for i in 73:
			var wb := Basis.from_euler(Vector3(i * 0.17, i * -0.31, i * 0.43))
			var hb := Grip.hand_basis(sk, side, wb)
			var grip := Vector3(i * 0.01, 1.0, 0.4)
			var wrist := grip + Grip.wrist_offset(sk, side, wb)
			var beta := Grip.incline(side)
			var roll := deg_to_rad(135.0 if side == "l" else 0.0)
			var radial := wb.x * cos(roll) + wb.z * sin(roll)
			var expected_distal := radial * cos(beta) + wb.y * sin(beta)
			check(absf((hb * (anatomy.indexward as Vector3)).dot(wb.y) - cos(beta)) < 0.00001, "Shaft diagonal is not thumb/index-ward")
			check((hb * (anatomy.distal as Vector3)).dot(expected_distal) > 0.99999, "Authored handshake direction changed")
			check((wrist + hb * Grip.grip_local(sk, side)).distance_to(grip) < 0.00001, "Wrist and hand basis disagree on shaft contact")
			check(absf(hb.determinant() - 1.0) < 0.00001, "Target hand frame is mirrored")
			var axe_hb := Grip.hand_basis(sk, side, wb, 0.0, "axe")
			var axe_roll := deg_to_rad(105.0 if side == "l" else 0.0)
			var axe_distal := (wb.x * cos(axe_roll) + wb.z * sin(axe_roll)) * cos(beta) + wb.y * sin(beta)
			check((axe_hb * (anatomy.distal as Vector3)).dot(axe_distal) > 0.99999, "Axe authored support direction changed")
			var axe_wrist := grip + Grip.wrist_offset(sk, side, wb, 0.0, 0.020, "axe")
			check((axe_wrist + axe_hb * Grip.grip_local(sk, side, 0.020)).distance_to(grip) < 0.00001, "Axe radius/offset/basis disagree")
			for requested_roll in [-PI, PI]:
				var rolled := Grip.hand_basis(sk, side, wb, requested_roll)
				var actual_roll := (rolled * (anatomy.distal as Vector3)).slide(wb.y).angle_to(radial)
				check(actual_roll <= Grip.MAX_GRIP_ROLL_RADIANS + 0.00001, "Independent roll is not bounded")
				check(absf((rolled * (anatomy.indexward as Vector3)).dot(wb.y) - cos(beta)) < 0.00001, "Roll changed shaft/web inclination")
	print("GRIP_ANATOMY_QA|passed=", checks, "|calibrated_handshake=true|skin_clearance=not_asserted")
	quit()
