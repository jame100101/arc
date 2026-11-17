extends SceneTree
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 if not ok:failures+=1
 print(('PASS|' if ok else 'FAIL|')+label)
func run():
 var a=load('res://scenes/field_run.tscn').instantiate();root.add_child(a)
 await process_frame
 var controls=a.get_node('FieldControls')
 controls.set_mouse_sensitivity(0.0041);controls.set_invert_y(true)
 check(is_equal_approx(controls.camera.mouse_sensitivity,0.0041) and controls.camera.invert_y,'settings apply to actual camera')
 a.queue_free();await process_frame;await process_frame
 var b=load('res://scenes/field_run.tscn').instantiate();root.add_child(b)
 await process_frame
 var restored=b.get_node('FieldControls')
 check(is_equal_approx(restored.mouse_sensitivity,0.0041),'sensitivity survives recreated field')
 check(restored.camera.invert_y,'invert Y survives recreated field')
 var hud=b.get_node('HUD');hud._open_menu('pause')
 check(is_equal_approx(hud._surface.get_node('Sensitivity').value,0.0041) and hud._surface.get_node('InvertY').button_pressed,'existing pause controls show saved values')
 hud._open_menu('')
 b.queue_free();await process_frame;await process_frame
 print('ROUNDTRIP|failures=',failures);quit(1 if failures else 0)
