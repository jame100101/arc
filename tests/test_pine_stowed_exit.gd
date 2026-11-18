extends SceneTree
var failures=[]
func _initialize():run.call_deferred()
func ticks(n:int):
 for i in n:await physics_frame;await process_frame
func run():
 var m=load('res://scenes/maps/pine_forest.tscn').instantiate();root.add_child(m);current_scene=m;await ticks(25)
 var target=m.firearm.targets[0]
 m.player.teleport(m._ground(target.point+Vector3(0,0,1.0))+Vector3.UP*.05,0)
 await ticks(15);Input.action_press('interact');await ticks(130);Input.action_release('interact');await ticks(10)
 if not m.firearm.equip():failures.append('pickup/equip')
 await ticks(40);m.firearm.unequip();await ticks(100)
 if not m.firearm.pose.back_stowed:failures.append('not stowed before exit')
 var sk=m.firearm.pose.get_skeleton()
 # Real scene detachment plus explicit late signal exercises the old callback gap.
 root.remove_child(m);current_scene=null
 sk.skeleton_updated.emit();await ticks(4)
 m.free();await ticks(4)
 var menu=load('res://scenes/front_menu.tscn').instantiate();root.add_child(menu);current_scene=menu;await ticks(3)
 print('PINE_STOWED_EXIT ',JSON.stringify({'failures':failures,'detached_late_skeleton_signal':true,'menu_returned':current_scene==menu,'method':'headless synthetic input plus late-signal injection; fixture teleport to pickup'}))
 quit(1 if failures.size() else 0)
