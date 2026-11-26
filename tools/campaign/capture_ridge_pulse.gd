extends "res://tests/test_pulse_route.gd"
const Recorder = preload("res://tools/campaign/ridge_gear_capture.gd")
var captured := false
func _press_for(n: int) -> void:
	if mode != "damage" or n!=82 or captured: await super._press_for(n);return
	captured=true
	var recording := Recorder.new()
	recording.begin(self,gun,ui,mission,output)
	await ticks(10)
	await super._press_for(n)
	await ticks(10)
	check(recording.stop(),"bounded first live Pulse contact sample")
