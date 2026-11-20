extends SceneTree
var m
var p
var fails:Array=[]
var events:Array=[]
var rows:Array=[]
var f:=0
func _initialize():run.call_deferred()
func tick(n:int=1):
 for i in n:
  await process_frame
  f+=1
func ok(test:String,v:bool,x=null):
 rows.append({"test":test,"pass":v,"evidence":x,"frame":f})
 print("CHECK ",JSON.stringify(rows[-1]))
 if not v:fails.append(test)
func key(on:bool,pad:bool=false):
 if pad:
  var e:=InputEventJoypadButton.new();e.button_index=JOY_BUTTON_X;e.pressed=on;e.device=0;Input.parse_input_event(e)
 else:
  var e:=InputEventKey.new();e.physical_keycode=KEY_E;e.pressed=on;Input.parse_input_event(e)
func pulse(pad:=false):
 key(true,pad);await tick(2);key(false,pad);await tick(2)
func row(id:String) -> Dictionary:
 for t in m._targets:
  if t.id==id:return t
 return {}
func place(id:String):
 var item:=row(id)
 var spot:Vector3=item.point + Vector3(-1.15,0,0)
 spot=m._ground(spot)
 p.teleport(spot+Vector3.UP*0.08,0.0)
 await tick(20)
 ok(id+" in actual range",str(m._nearest_target().get("id",""))==id,m._nearest_target().get("id",""))
func find_melee(item:Dictionary):
 for z in [1.0,-1.0]:
  for yaw in [0.0,PI,PI/2.0,-PI/2.0]:
   var spot:Vector3=item.body.global_position + Vector3(0,0,0.58*z)
   p.teleport(m._ground(spot)+Vector3.UP*0.06,yaw)
   await tick(22)
   if m._nearest_target().get("id","")==item.id and m.melee.can_reach_pickup(item):return true
 return false
func emitter(v):
 events.append(str(v))
func run():
 m=load("res://scenes/maps/pine_forest.tscn").instantiate()
 root.add_child(m);current_scene=m;p=m.player
 for i in 200:
  if m.ready_for_play:break
  await tick()
 if not m.ready_for_play: ok("forest readiness",false,m.placement_errors);finish();return
 await tick(20)
 m.interaction_committed.connect(emitter)
 ok("physical E/X defined",InputMap.action_get_events("interact").any(func(e):return e is InputEventKey and e.physical_keycode==KEY_E) and InputMap.action_get_events("interact").any(func(e):return e is InputEventJoypadButton and e.button_index==JOY_BUTTON_X))
 key(true,true);await tick(2);key(false,true);await tick(2)
 ok("X one press rifle",m.firearm.owns_rifle(),events)
 key(true,true);await tick(2)
 m.restart_run();await tick(7)
 ok("held X restart blocked",not m.firearm.owns_rifle() and m._require_interact_release,{"events":events,"held":Input.is_action_pressed("interact")})
 key(false,true);await tick(2);await pulse(true)
 ok("release then fresh X picks rifle",m.firearm.owns_rifle() and events.count("rifle")==2,events.duplicate())
 await pulse(true)
 ok("X bounce no duplicate",events.count("rifle")==2,events.duplicate())
 await place("supply_a");await pulse(false)
 ok("E tap supply A",m.cargo==1 and row("supply_a").taken)
 await place("supply_b");await pulse(true)
 ok("X tap supply B",m.cargo==2 and row("supply_b").taken)
 await place("battery");await pulse(true)
 var battery:=row("battery")
 ok("X tap battery functional",m.battery and battery.taken and events.count("battery")==1,{"battery":m.battery,"taken":battery.taken})
 ok("X tap battery visual hidden", not battery.detailed_visual.visible,{"detailed_visible":battery.detailed_visual.visible,"placeholder_visible":battery.visual.visible,"collision_layer":battery.body.collision_layer})
 await place("console");await pulse(true)
 ok("console short X leaves unpowered",not m.powered and m._hold==0.0)
 key(true,true);await tick(40)
 ok("console partial hold not committed",not m.powered and m._hold>0.0, m._hold)
 await tick(50);key(false,true);await tick(3)
 ok("console sustained X commits",m.powered and events.count("console")==1,events.duplicate())
 var targets:Array=m.melee.training_targets
 ok("3 stationary real targets",targets.size()==3 and targets.all(func(t):return not t.armed))
 var damaged=targets[0]
 var h0:int=damaged.health
 damaged.health=h0-1
 m.restart_run()
 await tick(20)
 var supply:=row("supply_a")
 var bat:=row("battery")
 var console:=row("console")
 var console_mat:StandardMaterial3D=console.detailed_visual.find_child("indicator_lens",true,false).material_override
 ok("restart restores prop visuals",not supply.taken and supply.detailed_visual.visible and is_zero_approx(supply.lid.rotation.x) and bat.detailed_visual.visible and not bat.taken and console_mat.emission_enabled==false and not m.powered,{"lid":supply.lid.rotation.x,"battery":bat.detailed_visual.visible,"emission":console_mat.emission_enabled})
 ok("restart restores target health",damaged.health==h0 and not damaged.armed,{"before":h0,"after":damaged.health})
 var item:Dictionary=m.melee.targets[0]
 var reachable:bool=await find_melee(item)
 ok("melee test pose reachable",reachable,{"target":item.id,"actual":m._nearest_target().get("id","")})
 if reachable:
  await pulse(false)
  ok("single E starts pending melee but not instant",m._pickup_id==item.id and not item.taken and not Input.is_action_pressed("interact"),{"pickup":m._pickup_id,"taken":item.taken})
  await tick(132)
  ok("animated melee completes after E release",item.taken and events.count(item.id)==1 and not item.visual.visible,{"events":events.duplicate(),"taken":item.taken,"mode":p.get_node("Model").pickup_motion.mode})
 m.restart_run()
 await tick(10)
 reachable=await find_melee(item)
 if reachable:
  await pulse(true)
  ok("single X starts pending melee but not instant",m._pickup_id==item.id and not item.taken and not Input.is_action_pressed("interact"))
  await tick(132)
  ok("animated melee completes after X release",item.taken and events.count(item.id)==2,events.duplicate())
 else:ok("second melee test pose reachable",false)
 var armor:Dictionary=m.armor.targets[0]
 var armor_spot:Vector3=armor.point + Vector3(-0.55,0,0)
 p.teleport(m._ground(armor_spot)+Vector3.UP*0.08,0.0)
 await tick(20)
 if m._nearest_target().get("id","")==armor.id:
  await pulse(true)
  ok("X tap armor equips",armor.taken and not armor.visual.visible and events.count(armor.id)==1,{"armor":armor.id,"taken":armor.taken,"visible":armor.visual.visible})
 else:ok("armor test pose reachable",false,{"actual":m._nearest_target().get("id",""),"goal":armor.id})
 finish()
func finish():
 var out:=FileAccess.open(str(OS.get_cmdline_user_args()[0]),FileAccess.WRITE)
 out.store_string(JSON.stringify({"rows":rows,"failures":fails,"method":"actual headless forest scene; synthetic Godot key/joypad events; teleport only as positional fixture; pre-restart target health seeded directly"}, "  "));out.close()
 print("COMPLETE ",fails)
 quit(0 if fails.is_empty() else 1)
