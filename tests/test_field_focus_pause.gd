extends SceneTree
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1
 print(('PASS|' if ok else 'FAIL|')+label)
func ticks(n:int):
 for i in n:await process_frame
func run():
 var mission=load('res://scenes/field_run.tscn').instantiate();root.add_child(mission)
 await ticks(30)
 var controls=mission.get_node('FieldControls');var hud=mission.get_node('HUD');var gun=mission.firearm
 gun.pickup_from(gun.targets[0]);gun.equip(true);gun.ammo=3;gun.reloading=true;gun.reload_time=1.0
 mission._hold=0.6;mission._active_id='cargo';Input.action_press('interact')
 root.focus_exited.emit()
 check(controls.menu_open and paused and not mission.player.input_enabled,'window signal pauses and disables player')
 check(hud._menu=='pause','existing pause menu visible')
 check(mission._hold==0.0 and mission._active_id=='','partial interaction cancelled')
 check(not gun.reloading and gun.reload_time==0.0,'reload interrupted without ammo transfer')
 check(gun.ammo==3 and gun.reserve==96,'ammunition preserved')
 root.focus_entered.emit();await ticks(2)
 check(controls.menu_open and paused,'regaining focus never resumes automatically')
 hud._open_menu('')
 check(not paused and mission.player.input_enabled,'explicit resume restores input')
 check(mission._require_interact_release,'held interact requires release after resume')
 Input.action_release('interact')
 hud._open_menu('inventory');root.focus_exited.emit()
 check(hud._menu=='inventory' and paused,'existing inventory preserved on focus loss')
 hud._open_menu('');mission.player.input_enabled=false
 root.focus_exited.emit();hud._open_menu('')
 check(not mission.player.input_enabled,'resume preserves previously disabled player')
 root.remove_child(mission)
 root.focus_exited.emit();check(not paused,'detached scene ignores focus before free')
 mission.queue_free();await ticks(3)
 root.focus_exited.emit();check(not paused,'freed scene has no stale focus callback')
 var early=load('res://scenes/field_run.tscn').instantiate();root.add_child(early)
 root.focus_exited.emit();await ticks(3)
 check(paused and early.get_node('HUD')._menu=='pause','early focus loss survives deferred HUD binding')
 early.get_node('HUD')._open_menu('');early.queue_free();await ticks(3)
 print('SUMMARY|',checks,'|',failures);quit(1 if failures else 0)
