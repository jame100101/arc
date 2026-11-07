extends SceneTree
## Offline CC0 KayKit 1.1 -> UBC rotation-only retargeter, sampled at 60 Hz.
## Run from the project:
## godot --headless --path . -s res://tools/build_kaykit_melee.gd -- --source=/absolute/Rig_Medium_CombatMelee.glb
## Input is parsed directly with GLTFDocument: no editor import or source asset
## is needed at runtime. The resulting AnimationLibrary preserves UBC lengths.
## Optional --align-arms writes kaykit_melee_aligned.res with direct primary-
## child-axis alignment for arms and wrist->hand mapping. This is a comparison
## mode, not a grip constraint: the source 2H idle itself has widely spaced
## wrists. Final support-hand IK is still required for a short weapon hilt.
##
## A mapped joint's desired global orientation is:
##   C * source_pose_global * inverse(source_rest_global) * inverse(C)
##     * target_rest_global
## C aligns source and target Skeleton3D coordinate frames. Local rotations are
## solved against the ACTUAL animated target parent. Unmapped intermediates
## retain local rest, so spine_02, clavicles and neck do not repeat a mapped
## ancestor's rotation. Source wrist + hand rotations collapse into UBC hand.
## Root translation/rotation tracks and all non-root translations/scales are
## intentionally omitted. Pelvis orientation retains source root rotation.
## No foot locking, hand IK, weapon constraint, or finger curl is fabricated.

const DEFAULT_SOURCE := "../research/kaykit/extracted/KayKit_Character_Animations_1.1/Animations/gltf/Rig_Medium/Rig_Medium_CombatMelee.glb"
const DEFAULT_OUTPUT := "res://assets/animations/kaykit_melee_cc0.res"
const TARGET_SCENE := "res://assets/characters/ubc_male/ubc_male.scn"
const HZ := 60.0
# target bone : source bone. Each source endpoint maps once, not to several
# target chain intermediates. hand globals include the preceding wrist joint.
const BONE_MAP := {
	"pelvis": "hips", "spine_01": "spine", "spine_03": "chest", "Head": "head",
	"upperarm_l": "upperarm.l", "lowerarm_l": "lowerarm.l", "hand_l": "hand.l",
	"upperarm_r": "upperarm.r", "lowerarm_r": "lowerarm.r", "hand_r": "hand.r",
	"thigh_l": "upperleg.l", "calf_l": "lowerleg.l", "foot_l": "foot.l", "ball_l": "toes.l",
	"thigh_r": "upperleg.r", "calf_r": "lowerleg.r", "foot_r": "foot.r", "ball_r": "toes.r",
}
const CLIPS := [
	"Melee_1H_Attack_Chop", "Melee_1H_Attack_Jump_Chop",
	"Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Attack_Slice_Horizontal", "Melee_1H_Attack_Stab",
	"Melee_2H_Attack_Chop", "Melee_2H_Attack_Slice", "Melee_2H_Attack_Spin",
	"Melee_2H_Attack_Spinning", "Melee_2H_Attack_Stab", "Melee_2H_Idle",
	"Melee_Block", "Melee_Block_Attack", "Melee_Block_Hit", "Melee_Blocking",
]
const LOOP_CLIPS := ["Melee_2H_Idle", "Melee_Blocking", "Melee_2H_Attack_Spinning"]

var align_arms := false
var child_alignment := {}
var source: Skeleton3D
var target: Skeleton3D
var source_order: Array[int] = []
var target_order: Array[int] = []
var source_rest: Array[Quaternion] = []
var target_rest: Array[Quaternion] = []
var source_global_rest: Array[Quaternion] = []
var target_global_rest: Array[Quaternion] = []
var mapped_indices := {}
var conversion := Quaternion.IDENTITY
var total_keys := 0
var maximum_rest_error := 0.0
var maximum_mapping_error := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var source_path := ProjectSettings.globalize_path("res://").path_join(DEFAULT_SOURCE).simplify_path()
	var output := DEFAULT_OUTPUT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="): source_path = arg.trim_prefix("--source=")
		elif arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		elif arg == "--align-arms": align_arms = true
		else:
			push_error("Unknown argument: " + arg)
			quit(2)
			return
	if align_arms and output == DEFAULT_OUTPUT:
		output = "res://assets/animations/kaykit_melee_aligned.res"
	if not FileAccess.file_exists(source_path):
		push_error("Missing official KayKit GLB: " + source_path)
		quit(2)
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(source_path, state)
	assert(err == OK, "Cannot parse KayKit GLB: %s" % err)
	var source_scene: Node = doc.generate_scene(state)
	root.add_child(source_scene)
	var target_scene: Node = (load(TARGET_SCENE) as PackedScene).instantiate()
	root.add_child(target_scene)
	source = source_scene.find_child("Skeleton3D", true, false) as Skeleton3D
	target = target_scene.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := source_scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert(source != null and target != null and player != null, "Missing skeleton/player")
	assert(source.get_bone_count() == 23 and target.get_bone_count() == 65, "Unexpected source/target rigs")
	source_order = _ordered_bones(source)
	target_order = _ordered_bones(target)
	source_rest = _local_rests(source)
	target_rest = _local_rests(target)
	source_global_rest = _globals(source, source_order, source_rest)
	target_global_rest = _globals(target, target_order, target_rest)
	conversion = (target.global_basis.orthonormalized().get_rotation_quaternion().inverse()
		* source.global_basis.orthonormalized().get_rotation_quaternion()).normalized()
	var used_source := {}
	for target_name in BONE_MAP:
		var target_bone := target.find_bone(target_name)
		var source_bone := source.find_bone(BONE_MAP[target_name])
		assert(target_bone >= 0 and source_bone >= 0, "Missing mapped bone: " + target_name)
		assert(not used_source.has(source_bone), "Source bone mapped twice")
		used_source[source_bone] = true
		mapped_indices[target_bone] = source_bone
	if align_arms:
		_setup_child_alignment()
		maximum_rest_error = -1.0 # Rest identity is intentionally not enforced in aligned mode.
	if not align_arms and not _validate_rest_identity():
		quit(1)
		return
	var library := AnimationLibrary.new()
	library.resource_name = "KayKit 1.1 CC0 melee retargeted to UBC"
	library.set_meta("source_url", "https://kaylousberg.itch.io/kaykit-character-animations")
	library.set_meta("source_license", "CC0 1.0 Universal; original KayKit 1.1 License.txt")
	library.set_meta("source_sha256", FileAccess.get_sha256(source_path))
	library.set_meta("retarget_method", "global-rest delta; actual target parent inverse; rotation-only; 60 Hz")
	var actual_map := {}
	for target_bone in mapped_indices:
		actual_map[target.get_bone_name(target_bone)] = source.get_bone_name(mapped_indices[target_bone])
	library.set_meta("target_bone_map", actual_map)
	library.set_meta("rest_identity_checked", not align_arms)
	library.set_meta("arm_alignment", "primary-child axes; wrists mapped to hands" if align_arms else "global rest delta")
	for clip_name in CLIPS:
		assert(player.has_animation(clip_name), "Missing requested clip: " + clip_name)
		var original := player.get_animation(clip_name)
		var animation := _retarget(original, clip_name)
		if animation == null:
			quit(1)
			return
		assert(library.add_animation(clip_name, animation) == OK)
		print("KAYKIT_CLIP|%s|seconds=%.6f|tracks=%d|samples=%d" % [clip_name, animation.length,
			animation.get_track_count(), animation.track_get_key_count(0)])
	var out_dir := ProjectSettings.globalize_path(output).get_base_dir()
	assert(DirAccess.make_dir_recursive_absolute(out_dir) == OK)
	assert(ResourceSaver.save(library, output, ResourceSaver.FLAG_COMPRESS) == OK)
	var reloaded := ResourceLoader.load(output, "AnimationLibrary", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	assert(reloaded != null and reloaded.get_animation_list().size() == CLIPS.size(), "Reload failed")
	for clip_name in CLIPS:
		if not _validate_clip(reloaded.get_animation(clip_name), clip_name):
			quit(1)
			return
	print("KAYKIT_PASS|clips=%d|mapped_bones=%d|rotation_tracks_per_clip=64|keys=%d|rest_error_rad=%.8f|mapping_error_rad=%.8f|output=%s" % [
		CLIPS.size(), mapped_indices.size(), total_keys, maximum_rest_error, maximum_mapping_error, output])
	source_scene.free()
	target_scene.free()
	quit(0)

func _ordered_bones(skeleton: Skeleton3D) -> Array[int]:
	var result: Array[int] = []
	var visited := {}
	for bone in skeleton.get_bone_count():
		_append_parent_first(skeleton, bone, visited, result)
	assert(result.size() == skeleton.get_bone_count())
	return result

func _append_parent_first(skeleton: Skeleton3D, bone: int, visited: Dictionary, result: Array[int]) -> void:
	if visited.has(bone): return
	var parent := skeleton.get_bone_parent(bone)
	if parent >= 0: _append_parent_first(skeleton, parent, visited, result)
	visited[bone] = true
	result.append(bone)

func _local_rests(skeleton: Skeleton3D) -> Array[Quaternion]:
	var result: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		var q := skeleton.get_bone_rest(bone).basis.orthonormalized().get_rotation_quaternion().normalized()
		assert(_finite_unit(q), "Nonfinite rest")
		result.append(q)
	return result

func _globals(skeleton: Skeleton3D, order: Array[int], local: Array[Quaternion]) -> Array[Quaternion]:
	var result: Array[Quaternion] = []
	result.resize(skeleton.get_bone_count())
	for bone in order:
		var parent := skeleton.get_bone_parent(bone)
		result[bone] = ((result[parent] * local[bone]) if parent >= 0 else local[bone]).normalized()
	return result

func _target_locals(source_global: Array[Quaternion]) -> Array[Quaternion]:
	var result: Array[Quaternion] = []
	var target_global: Array[Quaternion] = []
	result.resize(target.get_bone_count())
	target_global.resize(target.get_bone_count())
	for bone in target_order:
		var parent := target.get_bone_parent(bone)
		var parent_rotation := target_global[parent] if parent >= 0 else Quaternion.IDENTITY
		var local := target_rest[bone]
		if mapped_indices.has(bone):
			var source_bone: int = mapped_indices[bone]
			var delta := source_global[source_bone] * source_global_rest[source_bone].inverse()
			var desired := (conversion * delta * conversion.inverse() * target_global_rest[bone]).normalized()
			if child_alignment.has(bone):
				desired = (conversion * source_global[source_bone] * (child_alignment[bone] as Quaternion)).normalized()
			local = (parent_rotation.inverse() * desired).normalized()
			var reconstructed := (parent_rotation * local).normalized()
			maximum_mapping_error = maxf(maximum_mapping_error, _angle(reconstructed, desired))
		result[bone] = local
		target_global[bone] = (parent_rotation * local).normalized()
	return result

func _validate_rest_identity() -> bool:
	var rest_result := _target_locals(source_global_rest)
	for bone in target.get_bone_count():
		maximum_rest_error = maxf(maximum_rest_error, _angle(rest_result[bone], target_rest[bone]))
	if maximum_rest_error >= 0.002:
		push_error("Retarget rest does not reproduce UBC rest")
		return false
	return true

func _retarget(original: Animation, clip_name: String) -> Animation:
	assert(original.length > 0.0, "Empty source clip")
	var source_tracks := {}
	for track in original.get_track_count():
		if original.track_get_type(track) != Animation.TYPE_ROTATION_3D: continue
		var path := original.track_get_path(track)
		assert(path.get_subname_count() == 1, "Unexpected source rotation path")
		var bone := source.find_bone(path.get_subname(0))
		assert(bone >= 0 and not source_tracks.has(bone), "Unknown/duplicate source rotation")
		source_tracks[bone] = track
	var animation := Animation.new()
	animation.resource_name = clip_name
	animation.length = original.length
	animation.step = 1.0 / HZ
	animation.loop_mode = Animation.LOOP_LINEAR if clip_name in LOOP_CLIPS else Animation.LOOP_NONE
	animation.set_meta("source_clip", clip_name)
	animation.set_meta("source_rotation_bones", source_tracks.size())
	animation.set_meta("retarget_mapped_bones", mapped_indices.size())
	var target_tracks := {}
	var previous := {}
	for bone in target_order:
		if target.get_bone_name(bone) == "root": continue
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("Armature/Skeleton3D:" + target.get_bone_name(bone)))
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		animation.track_set_interpolation_loop_wrap(track, clip_name in LOOP_CLIPS)
		target_tracks[bone] = track
	var frame_count := _frame_count(original.length)
	for frame in frame_count + 1:
		var time := original.length if frame == frame_count else float(frame) / HZ
		var local_source: Array[Quaternion] = source_rest.duplicate()
		for bone in source_tracks:
			var q := original.rotation_track_interpolate(source_tracks[bone], time)
			assert(_finite_unit(q), "Invalid source quaternion in " + clip_name)
			local_source[bone] = q.normalized()
		var global_source := _globals(source, source_order, local_source)
		var local_target := _target_locals(global_source)
		for bone in target_tracks:
			var q: Quaternion = local_target[bone]
			assert(_finite_unit(q), "Invalid target quaternion in " + clip_name)
			if previous.has(bone) and (previous[bone] as Quaternion).dot(q) < 0.0:
				q = Quaternion(-q.x, -q.y, -q.z, -q.w)
			previous[bone] = q
			animation.rotation_track_insert_key(target_tracks[bone], time, q)
			total_keys += 1
	return animation if _validate_clip(animation, clip_name) else null

func _validate_clip(animation: Animation, clip_name: String) -> bool:
	if animation == null or animation.get_track_count() != target.get_bone_count() - 1:
		return _invalid("Incomplete target coverage: " + clip_name)
	var covered := {}
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			return _invalid("Translation/scale changes UBC lengths")
		var bone_name := String(animation.track_get_path(track).get_subname(0))
		if target.find_bone(bone_name) < 0 or bone_name == "root" or covered.has(bone_name):
			return _invalid("Unknown/duplicate target bone: " + bone_name)
		covered[bone_name] = true
		var count := animation.track_get_key_count(track)
		if count != _frame_count(animation.length) + 1:
			return _invalid("Sampling coverage mismatch: " + clip_name)
		if not is_zero_approx(animation.track_get_key_time(track, 0)):
			return _invalid("Missing first key: " + clip_name)
		if not is_equal_approx(animation.track_get_key_time(track, count - 1), animation.length):
			return _invalid("Missing final key: " + clip_name)
		for key in count:
			var q: Quaternion = animation.track_get_key_value(track, key)
			if not _finite_unit(q): return _invalid("Nonfinite saved quaternion")
			if key > 0:
				var dt := animation.track_get_key_time(track, key) - animation.track_get_key_time(track, key - 1)
				if dt <= 0.0 or dt > 1.0 / HZ + 0.00001:
					return _invalid("Irregular sampling: " + clip_name)
	if maximum_mapping_error >= 0.002: return _invalid("Global orientation reconstruction failed")
	return true

func _invalid(message: String) -> bool:
	push_error(message)
	return false

func _finite_unit(q: Quaternion) -> bool:
	return q.is_finite() and absf(q.length_squared() - 1.0) < 0.001

func _angle(a: Quaternion, b: Quaternion) -> float:
	return 2.0 * acos(clampf(absf(a.normalized().dot(b.normalized())), 0.0, 1.0))

func _frame_count(length: float) -> int:
	# GLTF lengths are float32. Avoid a duplicate last key a few nanoseconds
	# beyond an exact 60 Hz boundary (Godot merges such keys).
	return int(ceil(length * HZ - 0.0001))

func _setup_child_alignment() -> void:
	# Aim target local primary axes exactly along the animated source child
	# direction. The shortest-arc correction retains source global axial roll.
	# Wrist maps to UBC hand because both are at the forearm endpoint; KayKit's
	# extra hand segment is not used as a second upper/lower-arm rotation.
	var children := {
		"upperarm_l": ["lowerarm_l", "lowerarm.l"], "upperarm_r": ["lowerarm_r", "lowerarm.r"],
		"lowerarm_l": ["hand_l", "wrist.l"], "lowerarm_r": ["hand_r", "wrist.r"],
		"hand_l": ["middle_01_l", "hand.l"], "hand_r": ["middle_01_r", "hand.r"],
	}
	mapped_indices[target.find_bone("hand_l")] = source.find_bone("wrist.l")
	mapped_indices[target.find_bone("hand_r")] = source.find_bone("wrist.r")
	for target_name in children:
		var bone := target.find_bone(target_name)
		var target_child := target.find_bone(children[target_name][0])
		var source_child := source.find_bone(children[target_name][1])
		assert(target_child >= 0 and source_child >= 0)
		var target_axis := target.get_bone_rest(target_child).origin.normalized()
		var source_axis := source.get_bone_rest(source_child).origin.normalized()
		child_alignment[bone] = Quaternion(target_axis, source_axis).normalized()
