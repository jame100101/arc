extends SceneTree
var failures:=0
var passed:=0
var mission:Node
func _initialize():run.call_deferred()
func tick(n:int):
 for i in n:await physics_frame;await process_frame
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failures+=1
 print(("PASS|" if ok else "FAIL|")+label)
func run():
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 await tick(45)
 var gun=mission.firearm;var pc=mission.player
 pc.teleport(Vector3(0,0.04,12),0.0);await tick(30)
 check(gun.pickup_from(gun.targets[0]),"fixture takes registered rifle pickup")
 check(gun.equip(),"rifle equipped")
 await tick(40)
 var pos:Vector3=pc.global_position;var ammo:int=gun.ammo;var shots:int=gun.shots_fired
 gun.unequip();await tick(1)
 check(gun.holstering and gun.equipped,"stow starts without hiding or inventory transfer")
 check(not gun.unequip(),"repeated stow rejected")
 check(not gun.request_reload(),"reload rejected during stow")
 check(not mission.melee.equip_weapon("sword"),"equipment changes blocked during stow")
 Input.action_press("melee_attack");await tick(10);Input.action_release("melee_attack")
 check(gun.ammo==ammo and gun.shots_fired==shots,"no firing during stow")
 var t:float=gun.holster_time;pc.input_enabled=false;await tick(5)
 check(is_equal_approx(t,gun.holster_time),"disabled input pauses stow")
 pc.input_enabled=true;await tick(90)
 check(not gun.holstering and not gun.equipped,"stow completes")
 check(gun.pose.back_stowed and gun.pose.weapon.visible,"rifle remains on back")
 var idx:int=mission.melee._find("rifle")
 check(idx>=0 and not mission.melee.items[idx].equipped,"inventory transferred only at completion")
 check(pc.global_position.distance_to(pos)<0.01,"root does not move")
 check(gun.equip(),"re-equip remains available")
 await tick(20)
 check(not gun.pose.back_stowed and gun.pose.equipped,"re-equip clears back state")
 # Pickup request may initiate stow while interact is held, without overlapping hands.
 Input.action_press("interact");gun.unequip(true);await tick(1)
 check(gun.holstering,"pickup-triggered stow allowed while E held")
 Input.action_release("interact");await tick(90)
 check(not gun.equipped,"pickup-triggered stow completes")
 gun.equip();await tick(25)
 # Actual existing inventory sword; selecting it must wait, never teleport rifle.
 var sw=mission.melee.targets[0]
 mission.melee.items.append({"id":"sword","kind":"sword","name":"fixture sword","span":Vector2i(1,4),"grid":3,"cell":mission.melee._free_cell(Vector2i(1,4)),"equipped":false})
 check(not mission.melee.equip_weapon("sword") and gun.holstering,"switch queues behind real stow")
 await tick(90)
 check(not gun.equipped and mission.melee.main_hand=="sword","queued sword equips after rifle docks")
 mission.queue_free();await tick(5)
 print("SUMMARY|",passed," passed|",failures," failed");quit(1 if failures else 0)
