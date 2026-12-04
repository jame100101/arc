extends "res://tests/test_ridge_shoulder_audio_capture.gd"

var capture: AudioEffectCapture
var effect_index := -1
var keep := ""

func run() -> void:
	keep = output.get_base_dir()
	capture = AudioEffectCapture.new()
	capture.buffer_length = 3.0
	effect_index = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	print("ARC_AUDIO_BUS ", AudioServer.get_bus_name(0), " ", AudioServer.get_driver_name(), " ", AudioServer.get_mix_rate())
	await super.run()

func _hold_wall(msec: int) -> void:
	var until := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < until:
		await process_frame

func shoot(expected: int, label: String) -> bool:
	await _hold_wall(230)
	capture.clear_buffer()
	await _hold_wall(200)
	var onset_from := capture.get_frames_available()
	var previous_shots := int(mission.firearm.audio_shots_played)
	var fired := await super.shoot(expected, label)
	await _hold_wall(550)
	var remaining := capture.get_frames_available()
	var pcm := capture.get_buffer(remaining)
	var file := FileAccess.open(keep.path_join(label + ".f32le"), FileAccess.WRITE)
	if not check(pcm.size() >= 22000 and file != null and onset_from >= 6000, label + " real-time Master PCM with pre-trigger baseline",
		{"frames":pcm.size(), "pre_trigger_frames":onset_from, "mix_hz":AudioServer.get_mix_rate(), "discarded":capture.get_discarded_frames()}): return false
	for frame in pcm:
		file.store_float(frame.x)
		file.store_float(frame.y)
	file.close()
	return fired and check(int(mission.firearm.audio_shots_played) == previous_shots + 1, label + " one authored audio playback count")

func finish() -> void:
	if effect_index >= 0:
		AudioServer.remove_bus_effect(0,effect_index)
		effect_index = -1
	capture = null
	super.finish()
