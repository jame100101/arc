extends SceneTree
var mission:Node3D
var combat:Node3D
var player:PlayerController
var passed:=0
var failed:=0
var audio_created:=0
func _initialize() -> void:run.call_deferred()
func check(ok:bool,label:String) -> void:
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label)
func ticks(n:int) -> void:
 for i in n:await physics_frame;await process_frame
func key(code:Key) -> void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=true
 Input.parse_input_event(e)
 await ticks(1)
 e=e.duplicate();e.pressed=false;Input.parse_input_event(e)
 await ticks(1)
func prepared(kind:String) -> void:
 for a in ["move_forward","aim","melee_attack","interact"]:Input.action_release(a)
 combat.cancel_combat();combat._release_latch=false
 player.global_position=Vector3(0,.04,12);player.velocity=Vector3.ZERO
 combat.equip_weapon(kind)
 await ticks(50)
func clean(label:String) -> void:
 check(not combat.inspecting and combat.inspection_time==0.0 and combat.pose.inspection_progress<0.0,label)
func run() -> void:
 Engine.physics_ticks_per_second=60
 node_added.connect(func(node:Node):
  if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:audio_created+=1)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;player=mission.player
 await ticks(20)
 check(not combat.request_inspection(),"Empty hands reject inspection")
 for item in combat.targets:combat.pickup_from(item)
 for config in [["sword",KEY_I,"main"],["axe",KEY_I,"main"],["spear",KEY_I,"main"],["spear",KEY_O,"off"]]:
  await prepared(config[0])
  var id:int=combat.attack_id;var hits:int=combat.hit_count
  var energy:float=combat.vitals.energy
  var visual:Node3D=combat.pose.shield_visual if config[2]=="off" else combat.pose.weapon
  var rest:Transform3D=visual.transform
  await key(config[1])
  check(combat.inspecting and combat.inspection_hand==config[2],"Actual key starts inspection "+str(config))
  await ticks(30)
  var sampled:Transform3D=visual.transform
  check(sampled.origin.distance_to(rest.origin)>.035,"Visible lift "+str(config))
  await ticks(45)
  check(Quaternion(sampled.basis).angle_to(Quaternion(visual.basis))>.08,"Visible wrist turn "+str(config))
  check(not combat.request_inspection(config[2]),"Repeated request cannot restart inspection")
  check(combat.pose.grip_error_right<.05 and (config[2]!="off" or combat.pose.grip_error_left<.05),"Hand remains attached to inspected item")
  check(combat.phase=="idle" and combat.attack_id==id and combat.hit_count==hits and not player.melee_busy and combat.vitals.energy>=energy-.01,"Inspection does not attack, spend stamina or restrict locomotion")
  await ticks(80)
  clean("Inspection returns to idle "+str(config))
 await prepared("sword");combat.request_inspection();await ticks(35)
 Input.action_press("move_forward");await ticks(2);clean("Movement interrupts immediately");Input.action_release("move_forward")
 await prepared("sword");combat.request_inspection();await ticks(35)
 check(combat.request_attack(),"Attack can interrupt inspection");clean("Attack clears inspection")
 await prepared("sword");combat.request_inspection();await ticks(35)
 Input.action_press("aim");await ticks(2);clean("Guard interrupts inspection");Input.action_release("aim")
 await prepared("sword");combat.request_inspection();await ticks(35)
 combat.equip_weapon("axe");clean("Switching weapon clears inspection")
 await prepared("sword");combat.request_inspection();await ticks(35)
 combat.stow_weapon();clean("Stowing clears inspection")
 await prepared("sword");combat.request_inspection("off");await ticks(35)
 combat.stow_weapon("off");clean("Stowing inspected shield clears inspection")
 await prepared("sword");combat.request_inspection();await ticks(35)
 var controls:Node=mission.get_node("FieldControls");controls.set_menu_open(true);clean("Menu interruption clears inspection")
 controls.set_menu_open(false);await ticks(20);clean("Menu resume cannot restart inspection")
 combat.vitals.health=0
 check(not combat.request_inspection(),"Dead player cannot inspect")
 check(audio_created==0,"No audio sources from inspection or interruption")
 var roll_ok:=false
 for event in InputMap.action_get_events("roll"):
  if event is InputEventKey and event.physical_keycode==KEY_V:roll_ok=true
 check(roll_ok,"Original V roll binding retained")
 var other_bindings:=0
 for action in InputMap.get_actions():
  if action in ["weapon_inspect","shield_inspect"]:continue
  for event in InputMap.action_get_events(action):
   if event is InputEventKey and not event.ctrl_pressed and not event.shift_pressed and not event.alt_pressed and not event.meta_pressed and (event.physical_keycode in [KEY_I,KEY_O] or event.keycode in [KEY_I,KEY_O]):other_bindings+=1
 check(other_bindings==0,"I and O have no conflicting existing input bindings")
 print("RESULT|WEAPON_INSPECTION|passed=%d|failed=%d"%[passed,failed]);quit(1 if failed else 0)
