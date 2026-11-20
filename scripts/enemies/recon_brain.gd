extends RefCounted
## Deterministic game-state machine. World queries belong to the actor wrapper.
enum State { PATROL, SUSPICIOUS, ALERT, FOLLOW, SEARCH, RETURN, DEAD }
const NOTICE_SECONDS := 0.60
const FORGET_SECONDS := 0.45
const ALERT_SECONDS := 0.30
const LOST_SECONDS := 0.50
const SEARCH_SECONDS := 3.0
const REACH := 0.34

var state: State = State.PATROL
var waypoint_index := 0
var last_seen := Vector3.ZERO
var destination := Vector3.ZERO
var has_destination := false
var _timer := 0.0
var _notice := 0.0
var _lost := 0.0
var _points := PackedVector3Array()

func configure(points: PackedVector3Array) -> void:
	_points = points.duplicate()
	waypoint_index = 0
	_transition(State.PATROL)

func update(delta: float, origin: Vector3, visible: bool, observed_position: Vector3) -> void:
	has_destination = false
	if state == State.DEAD or not is_finite(delta) or delta <= 0.0:
		return
	_timer += delta
	if visible:
		last_seen = observed_position
	match state:
		State.PATROL, State.RETURN:
			if visible:
				_transition(State.SUSPICIOUS)
				_notice = delta
				_lost = 0.0
			else:
				_patrol(origin)
		State.SUSPICIOUS:
			if visible:
				_lost = 0.0
				_notice += delta
				if _notice >= NOTICE_SECONDS:
					_transition(State.ALERT)
			else:
				_notice = maxf(0.0, _notice - delta)
				_lost += delta
				if _lost >= FORGET_SECONDS:
					_transition(State.RETURN)
		State.ALERT:
			if _timer >= ALERT_SECONDS:
				_lost = 0.0
				_transition(State.FOLLOW)
		State.FOLLOW:
			if visible:
				_lost = 0.0
			else:
				_lost += delta
			if _lost >= LOST_SECONDS:
				_transition(State.SEARCH)
			_move_to(origin, last_seen)
		State.SEARCH:
			if visible:
				_lost = 0.0
				_transition(State.FOLLOW)
			elif _timer >= SEARCH_SECONDS:
				_transition(State.RETURN)
			else:
				_move_to(origin, last_seen)

func defeat() -> void:
	_transition(State.DEAD)
	has_destination = false

func _transition(next: State) -> void:
	state = next
	_timer = 0.0

func _patrol(origin: Vector3) -> void:
	if _points.is_empty():
		return
	if _distance(origin, _points[waypoint_index]) <= REACH:
		if state == State.RETURN:
			_transition(State.PATROL)
		waypoint_index = (waypoint_index + 1) % _points.size()
	_move_to(origin, _points[waypoint_index])

func _move_to(origin: Vector3, target: Vector3) -> void:
	destination = target
	has_destination = _distance(origin, target) > REACH

func _distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
