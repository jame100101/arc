extends SceneTree
var failures=[]
var evidence=[]
func _initialize():run.call_deferred()
func wait_scene(path:String):
 var start=Time.get_ticks_msec()
 while Time.get_ticks_msec()-start<90000:
  await process_frame
  if is_instance_valid(current_scene) and current_scene.scene_file_path==path:
   if 'ready_for_play' in current_scene and not current_scene.ready_for_play:continue
   return true
 return false
func menu():
 if current_scene!=null:current_scene.queue_free();await process_frame
 var n=load('res://scenes/front_menu.tscn').instantiate();root.add_child(n);current_scene=n;await process_frame;return n
func run():
 var n=await menu()
 if n.map_buttons[1].disabled or not '测试版' in n.entries[1].title:failures.append('forest test label/access')
 n.select_map(1);n.start_selected()
 if not await wait_scene('res://scenes/maps/pine_forest.tscn'):failures.append('forest entry failed');finish();return
 var m=current_scene
 evidence.append({'forest_ready':m.ready_for_play,'robot_shell':m.player.find_children('*','Skeleton3D',true,false).size()>0})
 m.get_node('HUD')._open_menu('pause');await process_frame
 if not paused:failures.append('forest pause')
 m.get_node('HUD')._return_to_front_menu()
 if not await wait_scene('res://scenes/front_menu.tscn'):failures.append('forest menu return');finish();return
 if paused:failures.append('pause leaked to menu')
 n=current_scene;n.select_map(1);n.start_selected();n.cancel_loading()
 for i in 8:await process_frame
 if current_scene!=n or n.loading:failures.append('cancel switched scene')
 n.select_map(0);n.start_selected()
 if not await wait_scene('res://scenes/field_run.tscn'):failures.append('training entry');finish();return
 m=current_scene
 for i in 5:await process_frame
 if m.melee.training_targets.size()<2:failures.append('training targets missing')
 evidence.append({'training_targets':m.melee.training_targets.size(),'training_scene':m.scene_file_path})
 m.get_node('HUD')._return_to_front_menu()
 if not await wait_scene('res://scenes/front_menu.tscn'):failures.append('training return')
 finish()
func finish():
 print('PINE_MENU_FLOW ',JSON.stringify({'failures':failures,'evidence':evidence,'method':'headless synthetic UI method calls; real threaded scene loading and transitions'}))
 quit(1 if failures.size() else 0)
