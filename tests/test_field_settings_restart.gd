extends SceneTree
func _initialize():run.call_deferred()
func run():
 var mission=load('res://scenes/field_run.tscn').instantiate();root.add_child(mission)
 await process_frame
 var controls=mission.get_node('FieldControls')
 var ok=is_equal_approx(controls.camera.mouse_sensitivity,0.0041) and controls.camera.invert_y
 print(('PASS|' if ok else 'FAIL|')+'new process reads saved camera preferences without setters')
 mission.queue_free();await process_frame;await process_frame;quit(0 if ok else 1)
