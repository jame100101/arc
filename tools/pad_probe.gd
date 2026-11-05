extends SceneTree
func _initialize():
 print('ACCEPT ',InputMap.action_get_events('ui_accept'))
 var e=InputEventJoypadButton.new()
 e.button_index=JOY_BUTTON_A
 e.pressed=true
 print('MATCH ',e.is_action_pressed('ui_accept'))
 quit()
