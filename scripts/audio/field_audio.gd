extends Node
## Original procedural feedback. No samples, music, or third-party audio assets.
## State-driven, bounded cues: grounded travel, actual landing, and committed
## interaction events. A held key does not replay a pickup or success sound.
@export var player_path: NodePath = ^"../Player"
@export var volume_db := -8.0
var _player: PlayerController
var _last_pos := Vector3.ZERO
var _stride := 0.0
var _players: Array[AudioStreamPlayer] = []
var _voice := 0
var _sounds := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = volume_db
		add_child(voice)
		_players.append(voice)
	_sounds["step"] = _tone(0.085, 118, 54, 0.22, 0.14)
	_sounds["land"] = _tone(0.16, 84, 34, 0.32, 0.2)
	_sounds["collect"] = _tone(0.17, 620, 930, 0.02, 0.15)
	_sounds["power"] = _tone(0.32, 175, 520, 0.012, 0.14)
	_sounds["complete"] = _tone(0.48, 390, 780, 0.006, 0.18)
	_sounds["menu"] = _tone(0.05, 570, 430, 0.01, 0.09)
	_bind.call_deferred()

func _bind() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	if _player:
		_last_pos = _player.global_position
		_player.landed.connect(func(impact: float, _severity: int):
			if impact > 2.0: _play("land",clampf(impact/8.0,0.4,1.0)))
	var mission := get_tree().get_first_node_in_group("mission")
	if mission:
		mission.interaction_committed.connect(func(id: String):
			_play("power" if id == "console" else "collect"))
		mission.mission_completed.connect(func(): _play("complete"))
	var controls := get_tree().get_first_node_in_group("field_controls")
	if controls and controls.has_signal("menu_changed"):
		controls.menu_changed.connect(func(_open: bool): _play("menu"))

func _process(_dt: float) -> void:
	if not _player or get_tree().paused: return
	var pos := _player.global_position
	var distance := Vector2(pos.x-_last_pos.x,pos.z-_last_pos.z).length()
	_last_pos = pos
	if distance > 1.0:
		_stride = 0.0
		return
	if _player.state != PlayerController.State.GROUND or not _player.is_on_floor():
		_stride = 0.0
		return
	_stride += distance
	var stride := 0.95 if _player.is_sprinting else (0.58 if _player.is_crouched else 0.72)
	if _stride >= stride:
		_stride = fmod(_stride,stride)
		_play("step",0.45 if _player.is_crouched else 0.8)

func _play(name: String, strength := 1.0) -> void:
	# Headless simulation advances faster than the audio mixing clock. It tests
	# game state, while rendered acceptance exercises the actual sound cues.
	if DisplayServer.get_name() == "headless" or not _sounds.has(name): return
	var voice: AudioStreamPlayer = _players[_voice]
	_voice = (_voice+1)%_players.size()
	voice.stream = _sounds[name]
	voice.volume_db = volume_db + linear_to_db(maxf(strength,0.01))
	voice.play()

func _tone(duration: float, start_hz: float, end_hz: float, noise: float, amplitude: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	var count := int(duration*rate)
	data.resize(count*2)
	var random := RandomNumberGenerator.new()
	random.seed = 19
	var phase := 0.0
	for i in count:
		var t := float(i)/rate
		var u := t/duration
		phase += TAU*lerpf(start_hz,end_hz,u)/rate
		var envelope := minf(t/0.004,1.0)*pow(1.0-u,2.3)
		var sample := (sin(phase)*0.8+sin(phase*2.02)*0.1+random.randf_range(-1,1)*noise)*envelope*amplitude
		data.encode_s16(i*2,int(clampf(sample,-1,1)*32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream

func _exit_tree() -> void:
	for voice in _players:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream = null
	_sounds.clear()
