extends SceneTree
var fails=[]
func _initialize():run.call_deferred()
func check(v:bool,s:String):
 if not v:fails.append(s)
func run():
 for id in ['human','endoskeleton','human']:
  change_scene_to_file('res://scenes/front_menu.tscn');await process_frame;await process_frame
  var menu=current_scene;menu.select_character(id);menu.select_map(0);menu.start_selected()
  check(menu.character_buttons[0].disabled,'loading disables selection')
  var count=0
  while current_scene==menu and count<1000:
   await process_frame;OS.delay_msec(10);count+=1
  check(current_scene!=menu,'map entered '+id)
  if current_scene==menu:break
  await physics_frame;await process_frame
  var pc=current_scene.player;var am=pc.get_node('Model');var sk=am.skeleton
  var pants=sk.find_child('FittedTrousers',true,false)
  check((pants!=null)==(id=='human'),'appearance '+id)
  check(sk.get_bone_count()==65,'65 bones '+id)
  if pants!=null:check(pants.skin==sk.find_child('SuperHero_Male',true,false).skin,'Skin identity')
 print('HUMAN_MENU ',JSON.stringify({'fails':fails,'sequence':['human','endoskeleton','human'],'boundary':'headless actual menu loading and training scenes; not mouse operation'}))
 quit(0 if fails.is_empty() else 1)
