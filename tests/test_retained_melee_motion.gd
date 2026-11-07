extends SceneTree
## Retained singlehand subset of original presentation regression. Removed two-hand same-weapon cases are replaced by dedicated dual-sword tests; thresholds unchanged.
## Run: UAL_EXTRAS=0 godot --headless --path . --fixed-fps 60 \
##      --script res://tests/test_melee_motion.gd
## Both AnimationPlayers are MANUAL and seek to the SAME absolute clip time
## before each comparison. Read the post-modifier snapshot, never the restored
## animation pose outside Skeleton3D's finalisation callback.

const Catalog = preload("res://scripts/game/melee_catalog.gd")
const CombatScript = preload("res://scripts/game/melee_system.gd")
const FREE_ARM := ["upperarm_l", "lowerarm_l", "hand_l"]
const GAITS := ["idle", "walk", "jog", "sprint"]
const POSE_EPSILON := 0.00001
const GRIP_EPSILON_M := 0.003
const STRIDE_EXCURSION_M := 0.12
const STRIDE_SAMPLES := 32
const PHASE_SAMPLES := 12

var baseline: CharacterAnimator
var subject: CharacterAnimator
var passed := 0
var failed := 0
var sample_count := 0
var baseline_snapshots := 0
var subject_snapshots := 0
var missed_snapshots := 0
var duplicate_snapshots := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String, detail := "") -> void:
	if ok:
		passed += 1
		print("PASS|", label, "|", detail)
	else:
		failed += 1
		push_error("FAIL|" + label + "|" + detail)


func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	baseline = _make_model(world, "UnarmedBaseline")
	subject = _make_model(world, "MeleeSubject")
	baseline.skeleton.skeleton_updated.connect(func(): baseline_snapshots += 1)
	subject.skeleton.skeleton_updated.connect(func(): subject_snapshots += 1)
	baseline.melee_pose.set_combat_state("", false, false, "idle", 0.0, false)
	# Align all subsequent seeks with the start of a process frame so the
	# next process_frame observes exactly one completed modifier pass.
	await process_frame
	check(subject.melee_pose.get_index() > subject.foot_ik.get_index(),
		"Melee modifier remains after foot IK")
	for clip in GAITS:
		check(subject.anim_player.has_animation(clip), "Fixture has source clip " + clip)
		if not subject.anim_player.has_animation(clip):
			quit(1)
			return
	for name in FREE_ARM:
		check(subject.skeleton.find_bone(name) >= 0, "Fixture has bone " + name)
		if subject.skeleton.find_bone(name) < 0:
			quit(1)
			return
	await _test_unarmed_seek_is_repeatable()
	await _test_empty_hand_keeps_locomotion()
	await _test_grips_and_finite_poses()
	await _test_attack_phase_seams()
	await _test_guard_transitions()
	await _test_release_and_disable()
	await _test_spear_grip_rejection()
	check(missed_snapshots == 0, "Every sample observes fresh finalised poses",
		"missing finalisations %d" % missed_snapshots)
	check(duplicate_snapshots == 0, "Exactly one modifier advance per sampled frame",
		"duplicate finalisations %d" % duplicate_snapshots)
	print("RESULT|MELEE_MOTION|passed=", passed, "|failed=", failed,
		"|sampled_frames=", sample_count)
	world.queue_free()
	await process_frame
	quit(1 if failed else 0)


func _make_model(parent: Node3D, label: String) -> CharacterAnimator:
	var model := CharacterAnimator.new()
	model.name = label
	parent.add_child(model)
	model.set_process(false)
	model.anim_tree.active = false
	model.anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	# This fixture isolates the melee layer. Other modifiers have their usual
	# neutral defaults, including zero foot-IK weight and no push/traverse IK.
	return model


func _seek(model: CharacterAnimator, clip: String, seconds: float) -> void:
	# Reset ALL bones, including tracks absent from this clip. A previous
	# finger curl or IK result must not become the next sample's source pose.
	model.skeleton.reset_bone_poses()
	if model.anim_player.current_animation != clip:
		model.anim_player.play(clip)
	model.anim_player.seek(seconds, true)


func _sample(clip: String, seconds: float, kind: String, two: bool,
		phase: String, progress: float, shield := false, enabled := true) -> Dictionary:
	subject.melee_pose.blocked_pose = false
	subject.melee_pose.set_combat_state(kind, two, shield, phase, progress, enabled)
	var baseline_before := baseline_snapshots
	var subject_before := subject_snapshots
	_seek(baseline, clip, seconds)
	_seek(subject, clip, seconds)
	baseline.skeleton.advance(1.0 / 60.0)
	subject.skeleton.advance(1.0 / 60.0)
	# Read last frame's finalisation at the next process boundary. Automatic
	# player playback is disabled, so this is exactly one rendered 60Hz step.
	await process_frame
	if baseline_snapshots <= baseline_before or subject_snapshots <= subject_before:
		missed_snapshots += 1
		await process_frame
	if baseline_snapshots - baseline_before > 1 or subject_snapshots - subject_before > 1:
		duplicate_snapshots += 1
	sample_count += 1
	var result := {
		"baseline": baseline._final_pose.duplicate(),
		"subject": subject._final_pose.duplicate(),
		"weapon": Transform3D.IDENTITY,
		"tip": subject.melee_pose.get_weapon_tip_world(),
		"base": subject.melee_pose.get_weapon_base_world(),
		"phase": phase,
		"kind": kind,
		"two_handed": two,
		"carry_mode": subject.melee_pose.carry_mode,
		"progress": progress,
		"source": subject.melee_pose.get_debug_state().get("source_clip", ""),
		"source_time": subject.melee_pose.get_debug_state().get("source_time", 0.0),
	}
	if is_instance_valid(subject.melee_pose.weapon):
		result.weapon = subject.melee_pose.weapon.transform
	return result


func _bone(poses: Array, name: String) -> Transform3D:
	return poses[subject.skeleton.find_bone(name)]


func _transform_error(a: Transform3D, b: Transform3D) -> float:
	# Component-space comparison avoids quaternion angle_to() roundoff near
	# zero and detects position, rotation AND scale changes to the free arm.
	return maxf(a.origin.distance_to(b.origin), maxf(a.basis.x.distance_to(b.basis.x),
		maxf(a.basis.y.distance_to(b.basis.y), a.basis.z.distance_to(b.basis.z))))


func _max_bone_error(row: Dictionary, names: Array) -> float:
	var maximum := 0.0
	for name in names:
		maximum = maxf(maximum, _transform_error(_bone(row.baseline, name),
			_bone(row.subject, name)))
	return maximum


func _diameter(points: Array[Vector3]) -> float:
	var maximum := 0.0
	for i in points.size():
		for j in range(i + 1, points.size()):
			maximum = maxf(maximum, points[i].distance_to(points[j]))
	return maximum


func _finite(row: Dictionary) -> bool:
	if row.subject.size() != subject.skeleton.get_bone_count():
		return false
	for xf: Transform3D in row.subject:
		if not xf.is_finite() or absf(xf.basis.determinant() - 1.0) > 0.005:
			return false
	var weapon: Transform3D = row.weapon
	return weapon.is_finite() and absf(weapon.basis.determinant() - 1.0) < 0.005 \
		and row.tip.is_finite() and row.base.is_finite()


func _grip_center(poses: Array, side: String, kind: String = "", two_handed: bool = false, carry_mode: String = "combat") -> Vector3:
	# Independent geometric measurement from the FINAL palm pose and rest
	# knuckle frame; do not trust the modifier's self-reported grip error.
	var sk := subject.skeleton
	var a := sk.get_bone_rest(sk.find_bone("index_01_" + side)).origin
	var b := sk.get_bone_rest(sk.find_bone("pinky_01_" + side)).origin
	var across := (a - b).normalized()
	var along := ((a + b) * 0.5).slide(across).normalized()
	var out := along.cross(across).normalized() * (-1.0 if side == "l" else 1.0)
	var contact := along * 0.087 - out * 0.025
	if two_handed and kind in ["sword", "axe"] and carry_mode == "combat":
		# Independent measured UBC web calibration, not a runtime-helper call.
		# The shaft crosses the palm diagonally; its center is one radius
		# inward from the measured web surface (80 / 65 / -12 mm).
		var incline := deg_to_rad(25.0 if side == "l" else 35.0)
		var shaft_radius := 0.020 if kind == "axe" else 0.018
		var distal_contact := 0.080 - tan(incline) * (0.065 - 0.020)
		contact = along * distal_contact + across * 0.020 + out * (-0.012 - shaft_radius)
	return _bone(poses, "hand_" + side) * contact


func _grip_error(row: Dictionary, side: String) -> float:
	var marker := subject.melee_pose.weapon.get_node("GripLeft" if side == "l" else "GripRight") as Marker3D
	var target: Vector3 = row.weapon * marker.position
	return _grip_center(row.subject, side, row.get("kind", ""), row.get("two_handed", false), row.get("carry_mode", "combat")).distance_to(target)


func _test_unarmed_seek_is_repeatable() -> void:
	for clip in GAITS:
		var time := subject.anim_player.get_animation(clip).length * 0.37
		var first := await _sample(clip, time, "", false, "idle", 0.0, false, false)
		await _sample(clip, time * 0.25, "sword", true, "attack", 0.75)
		var repeat := await _sample(clip, time, "", false, "idle", 0.0, false, false)
		var error := _max_bone_error(repeat, FREE_ARM)
		for name in FREE_ARM:
			error = maxf(error, _transform_error(_bone(first.subject, name), _bone(repeat.subject, name)))
		check(error <= POSE_EPSILON, "Identical seek restores source pose " + clip,
			"max component error %.9f" % error)


func _test_empty_hand_keeps_locomotion() -> void:
	for kind in ["sword", "axe", "spear"]:
		for clip in GAITS:
			var max_error := 0.0
			var max_right_error := 0.0
			var finite := true
			var unarmed_points: Array[Vector3] = []
			var armed_points: Array[Vector3] = []
			var length := subject.anim_player.get_animation(clip).length
			for i in range(STRIDE_SAMPLES + 1):
				# Avoid wrap-to-start ambiguity at an animation's exact length.
				var time := length * float(i) / float(STRIDE_SAMPLES + 1)
				var row := await _sample(clip, time, kind, false, "idle", 0.0)
				max_error = maxf(max_error, _max_bone_error(row, FREE_ARM))
				max_right_error = maxf(max_right_error, _grip_error(row, "r"))
				finite = finite and _finite(row)
				# Shoulder-relative excursion excludes pelvis bounce and root motion.
				unarmed_points.append(_bone(row.baseline, "hand_l").origin - _bone(row.baseline, "upperarm_l").origin)
				armed_points.append(_bone(row.subject, "hand_l").origin - _bone(row.subject, "upperarm_l").origin)
			var label: String = kind + " / " + clip
			check(max_error <= POSE_EPSILON, "Empty left arm equals unarmed source " + label,
				"upperarm/lowerarm/hand max component error %.9f" % max_error)
			check(finite and max_right_error < GRIP_EPSILON_M,
				"One-hand carry stays finite and attached " + label, "palm-to-grip %.6fm" % max_right_error)
			if clip != "idle":
				var expected := _diameter(unarmed_points)
				var actual := _diameter(armed_points)
				check(expected > STRIDE_EXCURSION_M, "Source stride has meaningful arm swing " + label,
					"shoulder-relative wrist excursion %.4fm" % expected)
				check(actual > STRIDE_EXCURSION_M and absf(actual - expected) <= POSE_EPSILON,
					"Empty wrist preserves full stride excursion " + label,
					"armed %.4fm / unarmed %.4fm" % [actual, expected])


func _test_grips_and_finite_poses() -> void:
	for kind in ["sword", "axe", "spear"]:
		for two in [false]:
			for clip in ["idle", "sprint", "crouch_walk"]:
				var max_right := 0.0
				var max_left := 0.0
				var right_location := ""
				var left_location := ""
				var finite := true
				var length := subject.anim_player.get_animation(clip).length
				for phase in ["idle", "windup", "attack", "recovery", "block", "stagger"]:
					for i in range(PHASE_SAMPLES + 1):
						var p := float(i) / PHASE_SAMPLES
						var row := await _sample(clip, length * p * 0.9, kind, two, phase, p)
						finite = finite and _finite(row)
						var right_error := _grip_error(row, "r")
						if right_error > max_right:
							right_location = "%s p=%.5f source_t=%.5f reach_clamp=%.6fm" % [
								phase, p, length * p * 0.9, subject.melee_pose.reach_error]
						max_right = maxf(max_right, right_error)
						if two:
							var left_error := _grip_error(row, "l")
							if left_error > max_left:
								left_location = "%s p=%.5f source_t=%.5f reach_clamp=%.6fm" % [
									phase, p, length * p * 0.9, subject.melee_pose.reach_error]
							max_left = maxf(max_left, left_error)
				var label := "%s / %dh / %s" % [kind, 2 if two else 1, clip]
				check(finite, "All phases have finite rigid poses " + label)
				check(max_right < GRIP_EPSILON_M, "Right palm follows actual grip marker " + label,
					"max %.6fm at %s" % [max_right, right_location])
				if two:
					check(max_left < GRIP_EPSILON_M, "Support palm follows actual grip marker " + label,
						"max %.6fm at %s" % [max_left, left_location])


func _test_attack_phase_seams() -> void:
	# Freeze the locomotion source: advancing it across a seam would confound
	# clip continuity with ordinary locomotion. Combat progress changes only.
	for kind in ["sword", "axe", "spear"]:
		for two in [false]:
			# Settle the new 0.22-second full-body equip blend before comparing
			# equal clip endpoints. Equip interpolation is a separate transition.
			for settle in 32:
				await _sample("idle", 0.31, kind, two, "idle", 0.0)
			var label := "%s / %dh" % [kind, 2 if two else 1]
			for pair in [["windup", "attack"], ["attack", "recovery"]]:
				var before := await _sample("idle", 0.31, kind, two, pair[0], 1.0)
				var after := await _sample("idle", 0.31, kind, two, pair[1], 0.0)
				var point_jump: float = maxf(before.tip.distance_to(after.tip), before.base.distance_to(after.base))
				var hand_jump := _bone(before.subject, "hand_r").origin.distance_to(_bone(after.subject, "hand_r").origin)
				if two:
					hand_jump = maxf(hand_jump, _bone(before.subject, "hand_l").origin.distance_to(_bone(after.subject, "hand_l").origin))
				var angular_jump := _rotation_delta(before.weapon, after.weapon)
				check(_finite(before) and _finite(after) and point_jump < 0.003
					and hand_jump < 0.003 and angular_jump < deg_to_rad(0.5),
					"Attack phase seam " + label + " / " + pair[0] + " to " + pair[1],
					"weapon %.6fm / hand %.6fm / %.4fdeg" % [point_jump, hand_jump, rad_to_deg(angular_jump)])
			# Check the whole attack at 60 Hz with the weapon's actual phase
			# durations. A large jump cannot hide between endpoint-only tests.
			var previous: Dictionary = {}
			var maximum_tip_step := 0.0
			var maximum_hand_step := 0.0
			var maximum_angle_step := 0.0
			var maximum_tip_location := ""
			var maximum_hand_location := ""
			var finite := true
			# Begin a real attack from at least half a second of stable carry,
			# not from the discontinuous endpoint fixture above.
			for i in 32:
				previous = await _sample("idle", 0.31, kind, two, "idle", 0.0)
			for phase in ["windup", "attack", "recovery"]:
				var duration_key: String = ("two_" if two else "") + ("active" if phase == "attack" else phase)
				var duration := float(Catalog.DATA[kind][duration_key])
				var steps := maxi(2, ceili(duration * 60.0))
				for i in range(steps + 1):
					var row := await _sample("idle", 0.31, kind, two, phase, minf(float(i) / 60.0 / duration, 1.0))
					finite = finite and _finite(row)
					if not previous.is_empty():
						var location := "%s %.5f -> %s %.5f (source %s %.5f -> %s %.5f)" % [
							previous.phase, previous.progress, row.phase, row.progress,
							previous.source, previous.source_time, row.source, row.source_time]
						if previous.tip.distance_to(row.tip) > maximum_tip_step:
							maximum_tip_location = location
						if _bone(previous.subject, "hand_r").origin.distance_to(_bone(row.subject, "hand_r").origin) > maximum_hand_step:
							maximum_hand_location = location
						maximum_tip_step = maxf(maximum_tip_step, previous.tip.distance_to(row.tip))
						maximum_hand_step = maxf(maximum_hand_step,
							_bone(previous.subject, "hand_r").origin.distance_to(_bone(row.subject, "hand_r").origin))
						maximum_angle_step = maxf(maximum_angle_step, _rotation_delta(previous.weapon, row.weapon))
					previous = row
			check(finite and maximum_tip_step < 0.40 and maximum_hand_step < 0.16
				and maximum_angle_step < deg_to_rad(25.0), "Continuous attack trajectory " + label,
				"max 60Hz tip %.4fm / wrist %.4fm / %.2fdeg" % [maximum_tip_step,
					maximum_hand_step, rad_to_deg(maximum_angle_step)])
			print("TRAJECTORY_DIAGNOSTIC|", label, "|tip=", maximum_tip_location, "|wrist=", maximum_hand_location)


func _rotation_delta(a: Transform3D, b: Transform3D) -> float:
	return a.basis.orthonormalized().get_rotation_quaternion().angle_to(
		b.basis.orthonormalized().get_rotation_quaternion())


func _test_guard_transitions() -> void:
	for two in [false]:
		for shield in ([false, true] if not two else [false]):
			var previous := await _sample("idle", 0.31, "sword", two, "idle", 0.0, shield)
			# Settle the prior weapon/grip fixture before measuring guard-only
			# transitions. Repeated guards below still exercise interruption.
			for i in 32:
				previous = await _sample("idle", 0.31, "sword", two, "idle", 0.0, shield)
			var finite := true
			var max_tip_step := 0.0
			var max_tip_location := ""
			var max_shield_error := 0.0
			var max_right_wrist_step := 0.0
			var max_left_wrist_step := 0.0
			var max_chest_angle := 0.0
			for phase in ["block", "idle", "block", "idle"]:
				for i in 12:
					var row := await _sample("idle", 0.31, "sword", two, phase, 0.0, shield)
					finite = finite and _finite(row)
					if previous.tip.distance_to(row.tip) > max_tip_step:
						max_tip_location = "%s to %s sample %d" % [previous.phase, phase, i]
					max_tip_step = maxf(max_tip_step, previous.tip.distance_to(row.tip))
					max_right_wrist_step = maxf(max_right_wrist_step,
						_bone(previous.subject, "hand_r").origin.distance_to(_bone(row.subject, "hand_r").origin))
					max_left_wrist_step = maxf(max_left_wrist_step,
						_bone(previous.subject, "hand_l").origin.distance_to(_bone(row.subject, "hand_l").origin))
					max_chest_angle = maxf(max_chest_angle,
						_rotation_delta(_bone(previous.subject, "spine_03"), _bone(row.subject, "spine_03")))
					if shield:
						max_shield_error = maxf(max_shield_error, _grip_center(row.subject, "l").distance_to(
							subject.melee_pose.shield_visual.transform.origin))
					previous = row
			var label := "%dh / shield=%s" % [2 if two else 1, shield]
			check(finite and max_tip_step < 0.225, "Repeated guard transitions remain smooth " + label,
				"max 60Hz weapon-tip movement %.4fm" % max_tip_step)
			print("GUARD_DIAGNOSTIC|", label, "|", max_tip_location,
				"|max_right_wrist_m=", max_right_wrist_step, "|max_left_wrist_m=", max_left_wrist_step,
				"|max_chest_deg=", rad_to_deg(max_chest_angle))
			if shield:
				check(max_shield_error < GRIP_EPSILON_M, "Shield keeps real left-hand grip",
					"max %.6fm" % max_shield_error)


func _test_release_and_disable() -> void:
	for previous_state in [["sword", false, false], ["axe", false, false], ["sword", false, true]]:
		await _sample("sprint", 0.17, previous_state[0], previous_state[1], "block", 0.0, previous_state[2])
		var released := await _sample("sprint", 0.17, "sword", false, "idle", 0.0)
		check(_max_bone_error(released, FREE_ARM) <= POSE_EPSILON,
			"Released off hand resumes exact stride after " + str(previous_state))
	await _sample("sprint", 0.17, "sword", true, "attack", 0.8)
	var disabled := await _sample("sprint", 0.17, "sword", true, "attack", 0.8, false, false)
	var max_error := 0.0
	for i in subject.skeleton.get_bone_count():
		max_error = maxf(max_error, _transform_error(disabled.baseline[i], disabled.subject[i]))
	check(max_error <= POSE_EPSILON and not subject.melee_pose.weapon.visible,
		"Disabled combat returns entire skeleton to source and hides weapon",
		"max component error %.9f" % max_error)


func _test_spear_grip_rejection() -> void:
	# Unit-test the actual gameplay gate without constructing another mission.
	# The health gate requires vitals before rejecting a spear grip toggle.
	var combat = CombatScript.new()
	combat.vitals = FieldVitals.new()
	combat.main_hand = "spear"
	combat.phase = "idle"
	combat.two_handed = false
	check(not combat.toggle_grip() and not combat.two_handed,
		"Gameplay still rejects two-handed spear")
	combat.vitals.free()
	combat.free()
	var row := await _sample("jog", 0.27, "spear", true, "idle", 0.0)
	check(not subject.melee_pose.two_handed, "Presentation clamps invalid two-handed spear")
	check(_max_bone_error(row, FREE_ARM) <= POSE_EPSILON,
		"Invalid spear two-hand request still leaves empty arm on source stride")
