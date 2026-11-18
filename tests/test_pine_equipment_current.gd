extends SceneTree
var m
var failures=[]
var evidence=[]
func _initialize():run.call_deferred()
func tick(n:int):
 for i in n:await physics_frame;await process_frame
func acquire(item:Dictionary,offset:float)->void:
 var p:Vector3=item.body.global_position+Vector3(0,0,offset)
 p=m._ground(p)+Vector3.UP*0.05
 m.player.teleport(p,0.0);m.player.get_node('CameraRig').yaw=0.0;await tick(20)
 var nearest=m._nearest_target().get('id','')
 Input.action_press('interact');await tick(130);Input.action_release('interact');await tick(40)
 evidence.append({'id':item.id,'nearest':nearest,'taken':item.taken,'position':str(m.player.position)})
 if not item.taken:failures.append('pickup '+str(item.id))
func run():
 m=load('res://scenes/maps/pine_forest.tscn').instantiate();root.add_child(m);current_scene=m;await tick(25)
 if not m.ready_for_play:failures.append('map not ready');finish();return
 if m.firearm.targets.size()!=1:failures.append('rifle not registered');finish();return
 await acquire(m.firearm.targets[0],1.0)
 if not m.firearm.equip():failures.append('rifle equip failed')
 await tick(40);m.firearm.unequip();await tick(100)
 if not m.firearm.pose.back_stowed:failures.append('rifle back stow failed')
 await acquire(m.melee.targets[0],0.55)
 if not m.melee.equip_weapon('sword'):failures.append('sword equip failed')
 await acquire(m.armor.targets[0],-1.0)
 if not m.armor.equipped:failures.append('armor equip failed')
 var event:=InputEventAction.new();event.action='training_toggle';event.pressed=true
 m.melee._unhandled_input(event);await tick(2)
 if m.melee.training_targets.size()!=0:failures.append('training fixtures leaked into forest')
 m.restart_run();await tick(20)
 if m.firearm.owns_rifle() or m.armor.equipped or m.melee.items.size()!=0:failures.append('restart equipment leak')
 if m.firearm.targets[0].taken:failures.append('restart rifle not reset')
 finish()
func finish():
 print('PINE_EQUIPMENT ',JSON.stringify({'failures':failures,'evidence':evidence,'positioning':'fixture teleports for isolated pickup tests, not route acceptance'}));quit(1 if failures.size() else 0)
