extends RefCounted
## Scene-independent, sortie-local controller. The ridge scene owns proximity,
## actual enemy instances and authenticated defeat signals, and settlement.
signal wave_requested(attempt: int, wave: int)
signal defense_completed(attempt: int)

const WAVE_COUNTS := [2, 3]
const RELAY_SECONDS := 18.0
const INTERWAVE_SECONDS := 4.0
const MAX_STEP := 0.05

var attempt: int = 0
var wave: int = 0
var relay_seconds: float = 0.0
var complete := false
var started := false

var _wave_live := false
var _cancelled := false
var _respite: float = 0.0
var _defeated: Dictionary = {}

func reset_for_sortie() -> void:
	attempt += 1
	wave = 0
	relay_seconds = 0.0
	complete = false
	started = false
	_wave_live = false
	_cancelled = false
	_respite = 0.0
	_defeated.clear()

func cancel_sortie() -> void:
	# Old enemy callbacks after failure, leaving the scene, or redeploy must not score.
	_cancelled = true
	_wave_live = false

func advance(delta: float, on_relay_ground: bool, processing: bool) -> void:
	if attempt == 0 or _cancelled or complete or not processing or not is_finite(delta) or delta <= 0.0:
		return
	var dt := minf(delta, MAX_STEP)
	if not started:
		if not on_relay_ground:
			return
		started = true
		_begin_wave(1)
		return
	# The space has to be reoccupied to finish; moving outside restarts
	# uninterrupted relaying, not the enemy roster. Pause freezes both.
	if not on_relay_ground:
		relay_seconds = 0.0
		return
	relay_seconds = minf(RELAY_SECONDS, relay_seconds + dt)
	if not _wave_live and wave < WAVE_COUNTS.size():
		_respite -= dt
		if _respite <= 0.00001:
			_begin_wave(wave + 1)
	if not _wave_live and wave == WAVE_COUNTS.size() and relay_seconds >= RELAY_SECONDS - 0.00001:
		relay_seconds = RELAY_SECONDS
		complete = true
		defense_completed.emit(attempt)

func record_defeat(active_attempt: int, active_wave: int, roster_slot: int) -> bool:
	if _cancelled or complete or not _wave_live or attempt != active_attempt or wave != active_wave:
		return false
	if roster_slot < 0 or roster_slot >= WAVE_COUNTS[wave - 1] or _defeated.has(roster_slot):
		return false
	_defeated[roster_slot] = true
	if _defeated.size() == WAVE_COUNTS[wave - 1]:
		_wave_live = false
		_respite = INTERWAVE_SECONDS
	return true

func remaining_enemies() -> int:
	return WAVE_COUNTS[wave - 1] - _defeated.size() if _wave_live else 0

func _begin_wave(index: int) -> void:
	wave = index
	_defeated.clear()
	_wave_live = true
	wave_requested.emit(attempt, wave)
