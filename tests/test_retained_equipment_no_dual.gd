extends SceneTree
## Local removal candidate: real scene/input contract, not a naturalness certificate.
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label)
func ticks(n:int):
 for i in n:
  await physics_frame
  await process_frame
func run():
 var mission=load("res://scenes/field_run.tscn").instantiate()
 root.add_child(mission);current_scene=mission
 await ticks(20)
 var melee=mission.melee
 var inventory=mission.get_node("HUD")._inventory
 check(melee.targets.size()==4,"Only original four weapon pickups")
 check(not melee.Catalog.DATA.has("sword_off"),"No second-sword catalog entry")
 for item in melee.targets:check(melee.pickup_from(item),"Original pickup "+str(item.weapon))
 check(not melee.dual_wield and melee.main_hand=="sword" and melee.off_hand=="shield","Sword and shield remain real equipped items")
 check(not melee.equip_weapon("sword_off") and not melee.toggle_grip(),"Historical dual requests rejected")
 check(not InputMap.has_action("weapon_sword_off") and not InputMap.has_action("weapon_grip") and not InputMap.has_action("melee_attack_left"),"No dual input actions registered")
 var before=melee.get_state()
 for key in [KEY_X,KEY_5]:
  for down in [true,false]:
   var e=InputEventKey.new();e.physical_keycode=key;e.keycode=key;e.pressed=down;Input.parse_input_event(e)
 var mouse=InputEventMouseButton.new();mouse.button_index=MOUSE_BUTTON_MIDDLE;mouse.pressed=true;Input.parse_input_event(mouse)
 mouse=InputEventMouseButton.new();mouse.button_index=MOUSE_BUTTON_MIDDLE;mouse.pressed=false;Input.parse_input_event(mouse)
 await ticks(3)
 check(melee.attack_id==before.attack_id and melee.main_hand==before.main_hand and melee.off_hand==before.off_hand,"Removed physical keys and middle mouse have no equipment or attack effect")
 check(not melee.request_attack("l"),"No phantom left attack")
 for kind in ["sword","axe","spear"]:
  melee.cancel_combat()
  check(melee.equip_weapon(kind) and melee.main_hand==kind and not melee.dual_wield,"Retained main-hand equip "+kind)
  check(melee.off_hand=="shield","Shield remains equipped with "+kind)
 melee.pose.set_combat_state("sword",false,false,"idle",0.0,true,true,0,false,0.0,true,"l",0)
 check(not melee.pose.dual_wield and melee.pose.attack_hand=="r","Direct obsolete pose flags cannot enable dual")
 melee._update_pose()
 inventory.set_field_state({"melee":melee.get_state()})
 check(inventory.weapon_item_index("sword_off")==-1 and not inventory.weapon_grip.visible,"No live dual inventory item or button")
 check(not melee.get_state().controls.contains("双剑") and not melee.get_state().controls.contains("MMB"),"Controls describe retained equipment only")
 print("RESULT|RETAINED_NO_DUAL|passed=",passed,"|failed=",failed)
 quit(1 if failed else 0)
