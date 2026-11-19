extends SceneTree
# Actual threaded scene request + synthetic input. Hold only the menu's loader polling
# to expose a deterministic cancellation window even for a warm cached resource.
var results=[]
var failures=[]
func check(ok:bool,message:String):
 if not ok:failures.append(message)
func bindings()->Array:
 var out=[]
 for a in InputMap.get_actions():
  var events=[]
  for e in InputMap.action_get_events(a):events.append(e.as_text())
  out.append([a,InputMap.action_get_deadzone(a),events])
 return out
func event_for(mode:String,pressed:bool)->InputEvent:
 if mode in ['escape','focused_cancel']:
  var e=InputEventKey.new();e.keycode=KEY_ESCAPE if mode=='escape' else KEY_ENTER;e.physical_keycode=e.keycode;e.pressed=pressed;return e
 var e=InputEventJoypadButton.new();e.button_index=JOY_BUTTON_B if mode=='controller_b' else JOY_BUTTON_BACK;e.pressed=pressed;return e
func dispatch(e:InputEvent):
 Input.parse_input_event(e);await process_frame;await process_frame
func _initialize():run.call_deferred()
func run():
 var menu_bindings_unchanged=true
 for mode in ['escape','controller_b','focused_cancel']:
  change_scene_to_file('res://scenes/front_menu.tscn');await process_frame;await process_frame
  var m=current_scene;m.select_character('human');m.select_map(0)
  var initial_bindings=bindings()
  var summary=m.selection_summary.text
  var focus=m.start_button
  # Outside loading neither Escape nor B causes a transition or alters selection/focus.
  for outside in ['escape','controller_b']:
   await dispatch(event_for(outside,true));await dispatch(event_for(outside,false))
   check(current_scene==m and not m.loading and m.selected==0 and m.Appearance.active_id()=='human','outside '+outside)
   check(m.selection_summary.text==summary and root.gui_get_focus_owner()==focus,'outside selection/focus '+outside)
  m.set_process(false);m.start_selected()
  check(m.loading and root.gui_get_focus_owner()==m.back_button,'loading focus '+mode)
  # Release alone and Back are not interpreted as a cancel request.
  await dispatch(event_for('controller_b',false));check(m.loading,'release ignored '+mode)
  await dispatch(event_for('controller_back',true));await dispatch(event_for('controller_back',false));check(m.loading,'Back unchanged '+mode)
  await dispatch(event_for(mode,true));await dispatch(event_for(mode,false))
  var row={'mode':mode,'cancelled':not m.loading,'summary_restored':m.selection_summary.visible and m.selection_summary.text==summary,'selection_restored':m.selected==0 and m.Appearance.active_id()=='human','start_enabled':not m.start_button.disabled,'focus_start':root.gui_get_focus_owner()==m.start_button,'cancel_hidden':not m.back_button.visible,'progress_hidden':not m.progress_bar.visible}
  for field in row:
   if field!='mode':check(row[field],mode+' '+field)
  for b in m.map_buttons:check(not b.disabled,mode+' map enabled')
  for b in m.character_buttons:check(not b.disabled,mode+' character enabled')
  menu_bindings_unchanged=menu_bindings_unchanged and bindings()==initial_bindings
  check(bindings()==initial_bindings,mode+' menu InputMap unchanged')
  if m.loading:m.cancel_loading()
  m.set_process(true);m.start_selected()
  var n=0
  while current_scene==m and n<1000:
   await process_frame;OS.delay_msec(10);n+=1
  row['relaunch_entered']=current_scene!=m;check(row.relaunch_entered,mode+' relaunch');results.append(row)
  if current_scene==m:break
  await physics_frame;await process_frame
 print('LOADING_CANCEL_CHECK ',JSON.stringify({'results':results,'failures':failures,'menu_input_map_unchanged':menu_bindings_unchanged,'boundary':'cloud headless, synthetic keyboard/pad events; not physical controller'}))
 quit(0 if failures.is_empty() else 1)
