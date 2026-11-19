extends SceneTree
var fails=[]
func check(ok:bool,what:String):
 if not ok:fails.append(what)
func key(code:int):
 var e=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true;Input.parse_input_event(e)
 await process_frame;await process_frame
 e=e.duplicate();e.pressed=false;Input.parse_input_event(e);await process_frame
func _initialize():run.call_deferred()
func run():
 var m=load('res://scenes/front_menu.tscn').instantiate();root.add_child(m);current_scene=m
 await process_frame
 m.map_buttons[0].grab_focus()
 var sequence=[]
 for target in [m.map_buttons[1],m.character_buttons[0],m.character_buttons[1],m.start_button,m.quit_button,m.map_buttons[0]]:
  await key(KEY_TAB);sequence.append(str(root.gui_get_focus_owner().text));check(root.gui_get_focus_owner()==target,'Tab order')
 m.character_buttons[1].grab_focus();await key(KEY_ENTER)
 check(m.Appearance.active_id()=='human','Enter chooses human');check('人类' in m.selection_summary.text,'summary human')
 m.map_buttons[1].grab_focus();await key(KEY_ENTER)
 check(m.selected==1,'Enter chooses forest');check(m.start_button.text=='进入松林溪谷','contextual start');check('松林溪谷' in m.selection_summary.text,'summary map')
 m.character_buttons[0].grab_focus();await key(KEY_RIGHT)
 check(root.gui_get_focus_owner()==m.character_buttons[1],'right navigation')
 m.select_map(0);m.select_character('endoskeleton')
 print('MENU_UI_CHECK ',JSON.stringify({'fails':fails,'tab_sequence':sequence,'boundary':'synthetic keyboard events, no physical controller tested'}));quit(0 if fails.is_empty() else 1)
