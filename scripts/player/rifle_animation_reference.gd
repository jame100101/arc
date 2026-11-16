extends RefCounted
## Read-only, upper-body reference derived from the authored CC0 rifle run.
## configure(skeleton) loads the production-intended path below. Tests may
## inject an AnimationLibrary without copying anything into production.
## sample(reference_phase) accepts a normalized LEG phase with the measured
## clip offset already applied. There is no clock, integration or bone write.
## All dynamic outputs have zero DC. Retain the supported posture as the mean.

const LIBRARY_PATH := "res://assets/animations/kaykit_rifle_reference_cc0.res"
const CLIP := "Running_HoldingRifle"
const SAMPLE_COUNT := 256
const HARMONICS := 3
const CHEST_BONES := ["spine_01", "spine_03"]
const READ_BONES := ["spine_01", "spine_03", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]

var ready := false
var _fit: Dictionary = {}
var _metrics: Dictionary = {}

func configure(skeleton: Skeleton3D, library: AnimationLibrary = null) -> bool:
	ready = false
	_fit.clear()
	_metrics.clear()
	if skeleton == null or skeleton.get_bone_count() != 65:
		return false
	if library == null:
		if not ResourceLoader.exists(LIBRARY_PATH):
			return false
		library = load(LIBRARY_PATH) as AnimationLibrary
	if library == null or not library.has_animation(CLIP):
		return false
	var clip: Animation = library.get_animation(CLIP)
	if clip.length <= 0.0:
		return false
	var required := ["root", "spine_03", "upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r"]
	for name in required:
		if skeleton.find_bone(name) < 0:
			return false
	var rest: Array[Transform3D] = []
	var parents: Array[int] = []
	var order: Array[int] = []
	for bone in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_rest(bone))
		parents.append(skeleton.get_bone_parent(bone))
	for bone in skeleton.get_bone_count():
		_append_parent(bone, parents, order)
	var tracks: Dictionary = {}
	for name in READ_BONES:
		var bone: int = skeleton.find_bone(name)
		var track: int = clip.find_track(NodePath("Armature/Skeleton3D:" + name), Animation.TYPE_ROTATION_3D)
		if bone < 0 or track < 0:
			return false
		tracks[bone] = track
	var chest_index: int = skeleton.find_bone("spine_03")
	var raw: Dictionary = {"elbow_l": [], "elbow_r": []}
	var rotations: Dictionary = {}
	for name in CHEST_BONES:
		rotations[name] = []
	for index in SAMPLE_COUNT:
		var time: float = float(index) * clip.length / float(SAMPLE_COUNT)
		var local: Array[Transform3D] = rest.duplicate()
		for bone in tracks:
			local[bone].basis = Basis(clip.rotation_track_interpolate(tracks[bone], time).normalized())
		var global: Array[Transform3D] = []
		global.resize(rest.size())
		for bone in order:
			global[bone] = global[parents[bone]] * local[bone] if parents[bone] >= 0 else local[bone]
		for name in CHEST_BONES:
			rotations[name].append(local[skeleton.find_bone(name)].basis.get_rotation_quaternion().normalized())
		var chest_inverse: Basis = global[chest_index].basis.orthonormalized().inverse()
		for side in ["l", "r"]:
			var shoulder: Vector3 = global[skeleton.find_bone("upperarm_" + side)].origin
			var elbow: Vector3 = global[skeleton.find_bone("lowerarm_" + side)].origin
			# Relative to the shoulder and expressed in chest coordinates. This
			# excludes chest sway already returned by the two rotation channels.
			raw["elbow_" + side].append(chest_inverse * (elbow - shoulder))
	for name in CHEST_BONES:
		var mean_q: Quaternion = _quaternion_mean(rotations[name])
		var values: Array = []
		for q in rotations[name]:
			values.append(_log_rotation(mean_q.inverse() * (q as Quaternion)))
		raw[name] = values
		_metrics[name + "_source_mean_quaternion"] = mean_q
	for name in raw:
		_fit[name] = _fourier(raw[name])
		_metrics[name] = _channel_metrics(raw[name], _fit[name])
	_metrics["sample_count"] = SAMPLE_COUNT
	_metrics["harmonics"] = HARMONICS
	_metrics["source_clip_seconds"] = clip.length
	_metrics["rotation_units"] = "radians, bone-local mean tangent space"
	_metrics["elbow_units"] = "metres, chest-local shoulder-to-elbow offset deviation"
	ready = true
	return true

func sample(reference_phase: float) -> Dictionary:
	if not ready or not is_finite(reference_phase):
		return {}
	var phase: float = fposmod(reference_phase, 1.0)
	var r1: Vector3 = _evaluate(_fit["spine_01"], phase)
	var r3: Vector3 = _evaluate(_fit["spine_03"], phase)
	return {
		"spine_01_rotvec": r1,
		"spine_03_rotvec": r3,
		"spine_01_delta": _exp_rotation(r1),
		"spine_03_delta": _exp_rotation(r3),
		"elbow_l_delta_chest": _evaluate(_fit["elbow_l"], phase),
		"elbow_r_delta_chest": _evaluate(_fit["elbow_r"], phase),
	}

func metrics() -> Dictionary:
	return _metrics.duplicate(true)

## Multiply a local supported posture by a small source-derived local delta.
## Weight is deliberately supplied by the caller's locomotion/state blend.
static func supported_rotation(base: Quaternion, delta: Quaternion, weight: float) -> Quaternion:
	return (base * Quaternion.IDENTITY.slerp(delta, clampf(weight, 0.0, 1.0))).normalized()

## Convert the returned source deviation into a usable skeleton-space pole.
## The caller authors ONLY the stable mean pole of its actual weapon posture.
## Pass the POST-chest-rotation chest basis, and apply the deviation once.
## shoulder, chest_basis and the returned point must share skeleton space.
static func supported_elbow_pole(shoulder: Vector3, chest_basis: Basis,
		base_pole_offset_chest: Vector3, deviation_chest: Vector3, weight: float) -> Vector3:
	return shoulder + chest_basis.orthonormalized() * (base_pole_offset_chest + deviation_chest * clampf(weight, 0.0, 1.0))

static func _append_parent(bone: int, parents: Array[int], order: Array[int]) -> void:
	if bone in order:
		return
	if parents[bone] >= 0:
		_append_parent(parents[bone], parents, order)
	order.append(bone)

static func _quaternion_mean(values: Array) -> Quaternion:
	var anchor: Quaternion = values[0]
	var sum := Vector4.ZERO
	for value in values:
		var q: Quaternion = value
		var sign_value: float = -1.0 if anchor.dot(q) < 0.0 else 1.0
		sum += Vector4(q.x, q.y, q.z, q.w) * sign_value
	return Quaternion(sum.x, sum.y, sum.z, sum.w).normalized()

static func _log_rotation(value: Quaternion) -> Vector3:
	var q: Quaternion = value.normalized()
	if q.w < 0.0:
		q = Quaternion(-q.x, -q.y, -q.z, -q.w)
	var v := Vector3(q.x, q.y, q.z)
	var length: float = v.length()
	if length < 0.00000001:
		return v * 2.0
	return v * (2.0 * atan2(length, q.w) / length)

static func _exp_rotation(v: Vector3) -> Quaternion:
	var angle: float = v.length()
	return Quaternion.IDENTITY if angle < 0.00000001 else Quaternion(v / angle, angle).normalized()

static func _fourier(values: Array) -> Dictionary:
	var mean := Vector3.ZERO
	for value in values:
		mean += value as Vector3
	mean /= float(values.size())
	var variance := 0.0
	for value in values:
		variance += ((value as Vector3) - mean).length_squared()
	variance /= float(values.size())
	var effectively_static: bool = variance < 0.000000000001
	var cosine: Array[Vector3] = []
	var sine: Array[Vector3] = []
	for k in range(1, HARMONICS + 1):
		var c := Vector3.ZERO
		var s := Vector3.ZERO
		for i in values.size():
			var angle: float = TAU * float(k * i) / float(values.size())
			var centered: Vector3 = (values[i] as Vector3) - mean
			c += centered * cos(angle)
			s += centered * sin(angle)
		cosine.append(Vector3.ZERO if effectively_static else c * (2.0 / float(values.size())))
		sine.append(Vector3.ZERO if effectively_static else s * (2.0 / float(values.size())))
	return {"mean": mean, "cosine": cosine, "sine": sine, "effectively_static": effectively_static}

static func _evaluate(fit: Dictionary, phase: float) -> Vector3:
	var value := Vector3.ZERO
	for k in HARMONICS:
		var angle: float = TAU * float(k + 1) * phase
		value += (fit["cosine"][k] as Vector3) * cos(angle) + (fit["sine"][k] as Vector3) * sin(angle)
	return value

static func _channel_metrics(values: Array, fit: Dictionary) -> Dictionary:
	var max_length := 0.0
	var error_squared := 0.0
	var source_squared := 0.0
	var max_error := 0.0
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for i in values.size():
		var expected: Vector3 = (values[i] as Vector3) - (fit["mean"] as Vector3)
		var fitted: Vector3 = _evaluate(fit, float(i) / float(values.size()))
		var error: float = fitted.distance_to(expected)
		max_length = maxf(max_length, fitted.length())
		max_error = maxf(max_error, error)
		error_squared += error * error
		source_squared += expected.length_squared()
		low = low.min(fitted)
		high = high.max(fitted)
	return {"source_mean": fit["mean"], "peak_deviation_norm": max_length,
		"peak_to_peak_xyz": high - low, "fit_rms_error": sqrt(error_squared / float(values.size())),
		"fit_max_error": max_error, "source_rms_deviation": sqrt(source_squared / float(values.size())),
		"effectively_static": fit["effectively_static"],
		"retained_variance_fraction": 1.0 if fit["effectively_static"] else 1.0 - error_squared / source_squared}
