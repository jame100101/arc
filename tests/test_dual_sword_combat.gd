extends SceneTree
## Runtime authority tests. Teleports/pickups are declared fixtures; attack
## edges, queue consumption, collisions, and damage use actual runtime code.
var mission:Node3D
var combat:Node3D
var pc:PlayerController
var vitals:FieldVitals
var started:Array[Dictionary]=[]
var hits:Array[Dictionary]=[]
var passed:=0
var failed:=0
var audio_created:=0

class BladeProbe extends SkeletonModifier3D:
 var blocked_pose:=false
 var read_sides:Array[String]=[]
 var origin:=Vector3.ZERO
 func set_combat_state(_a,_b,_c,_d,_e,_f,_g,_h,_i,_j,_k,_l,_m):pass
 func get_weapon_base_world(side:String="") -> Vector3:
  read_sides.append(side)
  return origin+Vector3(2.0 if side=="l" else 0.0,1.2,1.0)
 func get_weapon_tip_world(side:String="") -> Vector3:
  read_sides.append(side)
  return origin+Vector3(2.0 if side=="l" else 0.0,1.2,2.0)
 func get_clearance_segments_world() -> Array:return []

class HitProbe extends StaticBody3D:
 var ids:Array[int]=[]
 var damage:=0
 func _ready():
  collision_layer=8;collision_mask=0
  var cs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(0.24,0.24,0.24);cs.shape=box;add_child(cs)
 func receive_hit(amount:int,id:int,_point:Vector3) -> bool:
  if ids.has(id):return false
  ids.append(id);damage+=amount;return true

func _initialize():run.call_deferred()
func check(ok:bool,label:String,detail:=""):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label+"|"+detail)
func ticks(n:int):
 for i in n:
  await physics_frame
  await process_frame
func release():
 for action in ["melee_attack","melee_attack_left","aim","interact"]:Input.action_release(action)
func events(e:Dictionary):
 if e.event=="attack_started":started.append(e.duplicate(true))
 elif e.event=="hit":hits.append(e.duplicate(true))
func pickup(kind:String) -> bool:
 for item in combat.targets:
  if item.weapon==kind:return combat.pickup_from(item)
 return false
func setup():
 release();combat.cancel_combat()
 combat.equip_weapon("sword")
 if not combat.dual_wield:combat.equip_weapon("sword_off")
 pc.teleport(Vector3(3.2,0.04,11.0),PI);pc.get_node("CameraRig").yaw=PI
 vitals.energy=275.0
 # Draw completion is real rendered contact, not a fixed frame assumption.
 for i in 180:
  if combat.pose.is_dual_combat_ready() and combat._can_act():break
  await ticks(1)
 check(combat.pose.is_dual_combat_ready() and combat._can_act(),"Setup reaches actual dual-hilt acquisition before authority assertions")
 started.clear();hits.clear()
func tap(button:=MOUSE_BUTTON_LEFT):
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.button_index=button;e.pressed=down;Input.parse_input_event(e)
 await ticks(1)
func wait_started(n:int) -> bool:
 for i in 150:
  if started.size()>=n:return true
  await ticks(1)
 return false
func test_ownership():
 check(combat.targets.size()==5,"Five distinct physical pickups, not one sword duplicated in equipment")
 check(pickup("sword"),"Main sword independently picked up")
 check(not combat.toggle_grip() and not combat.dual_wield and combat.items.size()==1,"X cannot create an unowned second sword")
 check(not combat.request_attack("l"),"Single sword cannot attack with nonexistent left blade")
 combat.two_handed=true
 check(not combat.two_handed and not combat.get_state().two_handed,"Legacy two-handed assignment cannot activate shared grip")
 var left_pickup:Dictionary={}
 for item in combat.targets:
  if item.weapon=="sword_off":left_pickup=item
 pc.teleport(left_pickup.point+Vector3(0,-0.31,-1.2),PI);pc.get_node("CameraRig").yaw=PI;await ticks(20)
 check(mission._line_of_sight(left_pickup) and mission._nearest_target().get("id","")=="weapon_sword_off","Independent left pickup has playable reach and clear line of sight")
 var key:=InputEventKey.new();key.physical_keycode=KEY_E;key.keycode=KEY_E;key.pressed=true;Input.parse_input_event(key)
 await ticks(85);key=InputEventKey.new();key.physical_keycode=KEY_E;key.keycode=KEY_E;key.pressed=false;Input.parse_input_event(key);await ticks(3)
 check(combat.items.size()==2 and combat._find("sword_off")>=0 and left_pickup.taken,"Real held E picks up separately owned left sword")
 check(combat.off_hand=="" and not combat.dual_wield,"Picking up off sword does not silently equip it")
 check(combat.toggle_grip() and combat.main_hand=="sword" and combat.off_hand=="sword_off","X equips genuinely owned separate left sword")
 check(combat.items[combat._find("sword")].equipped and combat.items[combat._find("sword_off")].equipped,"Dual swords retain independent equipped IDs")
 for kind in ["axe","spear","shield"]:check(pickup(kind),"Pickup fixture "+kind)
 check(not combat.dual_wield and combat.off_hand=="shield" and not combat.items[combat._find("sword_off")].equipped,"Shield pickup stows left sword instead of orphaning an equipped record")
 check(combat.toggle_grip() and not combat.items[combat._find("shield")].equipped,"Dual toggle transactionally replaces shield")
 var snapshot:Array=combat.items.duplicate(true)
 # Fill every genuinely free cell with a one-cell fixture, preserving the
 # canonical footprints of all owned equipment. Full-bag rollback is real.
 for y in combat.Catalog.GRID_SIZE.y:
  for x in combat.Catalog.GRID_SIZE.x:
   var cell:=Vector2i(x,y)
   if combat.can_place("",3,cell,Vector2i.ONE):
    var id:="filler_%d_%d"%[x,y]
    combat.items.append({"id":id,"kind":id,"span":Vector2i.ONE,"grid":3,"cell":cell,"equipped":false})
 var full:Array=combat.items.duplicate(true)
 check(not combat.stow_weapon("off") and combat.items==full and combat.dual_wield,"Full bag rejects left stow without losing ownership or dual state")
 check(not combat.equip_weapon("shield") and combat.items==full and combat.dual_wield,"Full bag shield swap preserves off sword when freed shield cells cannot fit its length")
 check(not combat.stow_weapon("main") and combat.items==full and combat.dual_wield,"Full bag dependent main-plus-left stow rolls back both hands")
 check(not combat.equip_weapon("axe") and combat.items==full and combat.dual_wield,"Main swap needing two sword footprints rolls back atomically on full bag")
 check(not combat.move_item("sword",3,Vector2i(9,5)) and combat.items==full,"Invalid drag leaves both hands and manifest untouched")
 combat.items=snapshot
 check(combat.equip_weapon("axe") and combat.off_hand=="" and not combat.dual_wield,"Axe replacement stows both swords and remains one handed")
 check(not combat.toggle_grip() and not combat.two_handed,"Axe never reactivates deleted shared-grip mode")
 check(not combat.equip_weapon("sword_off") and combat.main_hand=="axe","Off sword cannot bypass dual-sword pairing rule")
 check(combat.equip_weapon("shield") and combat.main_hand=="axe","Original axe plus shield remains supported")
 check(combat.equip_weapon("spear") and combat.off_hand=="shield" and not combat.two_handed,"Original singlehand spear plus shield remains supported")
 await setup()
 check(combat.stow_weapon("main") and combat.off_hand=="" and not combat.items[combat._find("sword_off")].equipped,"Stowing main sword also safely stows dependent left sword")
 await setup()
func test_singlehand_preservation():
 for spec in [["sword",95,22.0,0.26,0.34,0.62],["axe",125,30.0,0.34,0.34,0.68],["spear",105,25.0,0.27,0.24,0.40]]:
  release();combat.cancel_combat();combat.stow_weapon("off");combat.equip_weapon(spec[0])
  pc.teleport(Vector3(3.2,0.04,11.0),PI);await ticks(20);vitals.energy=275.0
  started.clear();combat.two_handed=true
  check(combat.request_attack() and not combat.two_handed and combat.attack_hand=="r",str(spec[0])+" original singlehand attack still starts")
  check(combat._attack_spec.damage==spec[1] and vitals.energy==275.0-spec[2] and combat._attack_spec.windup==spec[3] and combat._attack_spec.attack==spec[4] and combat._attack_spec.recovery==spec[5],str(spec[0])+" preserves exact original damage, stamina and timing")
  check(not combat.request_attack("l"),str(spec[0])+" no off sword means no phantom left attack")
  if spec[0]=="spear":check(not combat.request_attack(),"Spear retains single-stroke contract")
  else:
   check(combat.request_attack(),str(spec[0])+" still buffers its original onehand B cut")
   check(await wait_started(2),str(spec[0])+" original A to B chain remains usable")
   check(combat.combo_index==1 and combat.attack_hand=="r",str(spec[0])+" onehand B stays in right hand")
  await ticks(160)
  check(combat.phase=="idle",str(spec[0])+" singlehand stroke returns to idle")
 await setup()

func test_input_and_chain():
 await setup()
 var contacts:int=combat.contact_feedback_count
 await tap()
 check(started.size()==1 and combat.attack_hand=="r","Same-tick LMB click starts exactly one right sword stroke")
 await tap()
 check(combat.get_state().attack_buffered,"Second physical click queues one follow-up")
 var rejected:=0
 for i in 12:
  if not combat.request_attack():rejected+=1
 check(rejected==12 and vitals.energy==253.0,"Rapid input cannot stack queue, spend early, or reset queue lifetime")
 check(await wait_started(2),"First recovery links straight into left sword")
 check(started[1].attack_hand=="l" and started[1].combo_index==1 and started[1].combo_from_index==0 and combat.combo_chained,"Left chain carries previous right stroke identity")
 await tap();check(await wait_started(3),"Fresh third click links right B")
 await tap();check(await wait_started(4),"Fresh fourth click links left B")
 var signature:Array=[]
 for e in started:signature.append(str(e.combo_index)+e.attack_hand)
 check(signature==["0r","1l","2r","3l"],"Four clicks select independent R A / L A / R B / L B",str(signature))
 check(vitals.energy==187.0,"Each blade stroke costs canonical 22 stamina once")
 await ticks(150)
 check(started.size()==4 and combat.phase=="idle" and not combat.get_state().attack_buffered,"Four deliberate clicks finish exactly four finite strokes")
 check(hits.is_empty() and combat.contact_feedback_count==contacts and combat._hitstop_remaining==0.0,"Dual sword whiffs never fabricate damage or hitstop")
 await setup();await tap(MOUSE_BUTTON_MIDDLE)
 check(started.size()==1 and combat.attack_hand=="l" and combat.combo_index==1,"Middle mouse explicitly attacks left sword from idle")
 await tap(MOUSE_BUTTON_MIDDLE);check(await wait_started(2),"Repeated explicit left press queues another left stroke")
 check(started[1].attack_hand=="l" and started[1].combo_index==3 and started[1].combo_from_index==1,"Explicit repeated left attacks alternate A/B and preserve prior left side")
 await ticks(140)
 await setup();Input.action_press("melee_attack_left");await ticks(160)
 check(started.size()==1 and combat.phase=="idle","Held middle mouse never auto-fires")
 release();await ticks(2)
 await setup();Input.action_press("melee_attack");Input.action_press("melee_attack_left");await ticks(2);release()
 check(started.size()==1 and combat.attack_hand=="l" and not combat.get_state().attack_buffered,"Simultaneous buttons select one explicit left stroke without double charging")
func test_stamina_clock_and_cancel():
 for hz in [30,60,120]:
  await setup();combat.set_physics_process(false)
  combat.request_attack();combat.request_attack("l");combat._hitstop_remaining=1.2
  for i in hz:combat._physics_process(1.0/hz)
  check(combat.phase=="windup" and combat.progress==0.0 and combat.get_state().attack_buffered,"Contact-local hold retains explicit left buffer @"+str(hz))
  for i in hz*4:combat._physics_process(1.0/hz)
  check(started.size()==2 and started[1].attack_hand=="l" and combat.phase=="idle","Bounded left continuation completes correctly @"+str(hz))
  combat.set_physics_process(true)
 await setup();vitals.energy=22.0
 check(combat.request_attack() and not combat.request_attack("l"),"No stamina means no free queued left stroke")
 await ticks(150)
 check(started.size()==1 and vitals.energy==0.0,"Empty stamina never silently adds a second attack")
 await setup();combat.request_attack();combat.request_attack("l");vitals.energy=0.0
 await ticks(150)
 check(started.size()==1 and not combat.get_state().attack_buffered,"Stamina is rechecked when left buffer is consumed")
 vitals.energy=275.0;await ticks(90)
 check(started.size()==1,"Discarded input cannot revive after energy recovery")
 for reason in ["cancel","roll","jump","push","interact","disabled","menu"]:
  await setup();combat.request_attack();combat.request_attack("l")
  if reason=="cancel":combat.cancel_combat()
  elif reason=="roll":pc.state=PlayerController.State.ROLL
  elif reason=="jump":pc.state=PlayerController.State.AIR
  elif reason=="push":pc.is_pushing=true
  elif reason=="interact":Input.action_press("interact")
  elif reason=="disabled":pc.input_enabled=false
  else:mission.get_node("FieldControls").set_menu_open(true)
  combat._physics_process(1.0/60.0)
  check(combat.phase=="idle" and not combat.get_state().attack_buffered and combat._buffered_hand=="",reason+" clears both hands' pending continuation")
  if reason=="menu":
   Input.action_press("melee_attack_left");mission.get_node("FieldControls").set_menu_open(false)
   await ticks(8)
   check(started.size()==1,"Held middle click cannot leak from inventory into gameplay")
  pc.state=PlayerController.State.GROUND;pc.is_pushing=false;pc.input_enabled=true;release();await ticks(4)
  check(started.size()==1,reason+" cannot resurrect a cancelled swing")
 await setup();combat.request_attack();combat.request_attack("l")
 check(not combat.equip_weapon("shield") and not combat.toggle_grip() and not combat.stow_weapon(),"Both-hand combo forbids equipment changes mid-stroke")
func test_active_blade_authority():
 await setup();combat.cancel_combat();combat.set_physics_process(false)
 pc.teleport(Vector3(-14,0.04,8),PI);await ticks(20)
 var original:SkeletonModifier3D=combat.pose
 var probe:=BladeProbe.new();probe.origin=pc.global_position;combat.add_child(probe);combat.pose=probe
 var right:=HitProbe.new();right.position=probe.origin+Vector3(0,1.2,1.6);mission.add_child(right)
 var left:=HitProbe.new();left.position=probe.origin+Vector3(2,1.2,1.6);mission.add_child(left)
 await ticks(3)
 check(combat.request_attack(),"Right-blade collision fixture starts through authority")
 combat.phase="attack";combat.phase_time=0.0
 for i in 5:combat._physics_process(0.001)
 check(right.damage==95 and left.damage==0,"Only active right blade sweeps; inactive left blade never adds damage")
 check(right.ids.size()==1 and combat._hitstop_remaining>0.0,"Repeated right contact deduplicates ID and accepted hit starts local hitstop")
 check(probe.read_sides.all(func(s):return s=="r"),"Right collision explicitly reads right blade endpoints")
 var old_id:int=combat.attack_id
 combat.cancel_combat();probe.read_sides.clear()
 check(combat.request_attack("l"),"Independent left-blade collision fixture starts through authority")
 combat.phase="attack";combat.phase_time=0.0
 for i in 5:combat._physics_process(0.001)
 check(left.damage==95 and right.damage==95 and left.ids.size()==1 and combat.attack_id==old_id+1,"Left blade gets unique stroke ID and one canonical hit without resweeping right")
 check(probe.read_sides.all(func(s):return s=="l"),"Left collision explicitly reads left blade endpoints")
 combat.cancel_combat();right.queue_free();left.queue_free();await ticks(3)
 # A wall intersects only the left blade. Inactive blade collision must not
 # stop the right stroke, but left contact must cancel its pending follow-up.
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.position=probe.origin+Vector3(2,1.2,1.6)
 var cs:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(0.3,0.4,0.2);cs.shape=shape;wall.add_child(cs);mission.add_child(wall);await ticks(3)
 combat.request_attack();combat.phase="attack";combat.phase_time=0;combat._physics_process(0.001)
 check(combat.phase=="attack" and combat._hitstop_remaining==0.0,"Inactive left blade touching wall does not falsely hitstop right attack")
 combat.cancel_combat();combat.request_attack("l");combat.request_attack();combat.phase="attack";combat.phase_time=0;combat._physics_process(0.001)
 check(combat.phase=="recovery" and combat._combo_interrupted and not combat.get_state().attack_buffered and not combat.request_attack(),"Active left world contact interrupts and discards pending combo")
 check(combat._hitstop_remaining==0.0,"Wall contact cannot create accepted-target hitstop")
 wall.queue_free();combat.cancel_combat();combat.pose=original;probe.queue_free();combat.set_physics_process(true)
func test_guard_and_reset():
 await setup();Input.action_press("aim");await ticks(3)
 var result:Dictionary=combat.receive_attack(100,pc.global_position+pc.get_facing_forward()*2,40.0)
 check(result.absorbed==60 and result.damage==40 and not combat.two_handed,"Dual guard retains sword protection, never removed two-hand damage bonuses")
 vitals.energy=1.0;combat.receive_attack(100,pc.global_position+pc.get_facing_forward()*2,40.0)
 check(combat.phase=="stagger" and not combat.request_attack("l"),"Guard break prevents either hand from attacking")
 release();await ticks(55);combat.cancel_combat();combat.equip_weapon("shield");vitals.energy=275;Input.action_press("aim");await ticks(3)
 result=combat.receive_attack(100,pc.global_position+pc.get_facing_forward()*2,40.0)
 check(result.damage==0 and combat.off_hand=="shield" and not combat.dual_wield,"Shield replaces off sword and keeps original full frontal guard")
 release();await setup();combat.request_attack();combat.request_attack("l")
 vitals.apply_combat_damage(vitals.health);combat._physics_process(1.0/60.0)
 check(combat.phase=="idle" and not combat.get_state().attack_buffered and not combat.request_attack("l"),"Death cancels both blade authority and queue")
 mission.restart_run();await ticks(15)
 check(combat.items.is_empty() and not combat.dual_wield and not combat.two_handed and combat.attack_id==0 and combat.attack_hand=="r","Restart restores empty independent ownership and attack identity")
 check(combat.targets.all(func(t):return not t.taken and t.visual.visible),"Restart restores both separate sword pickups")
func run():
 Engine.physics_ticks_per_second=60
 node_added.connect(func(n):
  if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:audio_created+=1)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;pc=mission.player;vitals=mission.get_node("FieldVitals");vitals.recovery_per_second=0.0
 combat.combat_event.connect(events);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 await ticks(15)
 await test_ownership()
 await test_singlehand_preservation()
 await test_input_and_chain()
 await test_stamina_clock_and_cancel()
 await test_active_blade_authority()
 await test_guard_and_reset()
 check(audio_created==0,"Dual input, hits, misses, guard, interruption and reset create no audio")
 print("RESULT|DUAL_SWORD_COMBAT|passed=%d|failed=%d"%[passed,failed]);quit(1 if failed else 0)
