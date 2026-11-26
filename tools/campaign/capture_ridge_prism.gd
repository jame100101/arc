extends "res://tests/test_prism_route.gd"
const Recorder = preload("res://tools/campaign/ridge_gear_capture.gd")
func _held(n: int) -> void:
	if mode != "clear": await super._held(n);return
	var recording := Recorder.new()
	recording.begin(self,gun,ui,mission,output)
	await ticks(10)
	await super._held(n)
	await ticks(38)
	check(recording.stop(),"bounded simultaneous Prism contact sample")
