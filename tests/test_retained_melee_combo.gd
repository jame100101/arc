## Retained onehand combo regression; deleted 2H modes excluded, no thresholds changed.
extends SceneTree
## Real scene/input/swept-collision regressions. Teleports and inventory are
## fixtures; attacks, queue consumption and every target hit use runtime code.
var mission: Node3D
var combat: Node3D
var pc: PlayerController
var vitals: FieldVitals
var target: StaticBody3D
var passed := 0
var failed := 0
var started: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var audio_created := 0

func _initialize() -> void: run.call_deferred()
func check(ok:bool,label:String,detail:="") -> void:
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|")+label+"|"+detail)
func ticks(n:int) -> void:
 for i in n:
  await physics_frame
  await process_frame
func event(e:Dictionary) -> void:
 if e.event == "attack_started": started.append(e.duplicate())
 if e.event == "hit": hits.append(e.duplicate())
func added(node:Node) -> void:
 if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D: audio_created += 1
func release() -> void:
 for action in ["melee_attack","aim","interact"]: Input.action_release(action)
func setup(kind:="sword",two:=false,at:=Vector3(3.2,0.04,11.0)) -> void:
 release();combat.cancel_combat()
 combat.equip_weapon(kind)
 if combat.two_handed != two: combat.toggle_grip()
 pc.teleport(at,PI);pc.get_node("CameraRig").yaw=PI
 target.reset_target();vitals.energy=275.0
 await ticks(35)
 started.clear();hits.clear()
func press() -> void:
 Input.action_press("melee_attack");await ticks(1)
 Input.action_release("melee_attack");await ticks(1)
func same_tick_mouse_tap() -> void:
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
  Input.parse_input_event(e)
 await ticks(1)
func wait_started(count:int,limit:=150) -> bool:
 for i in limit:
  if started.size()>=count:return true
  await ticks(1)
 return false
func test_bounded_pair(kind:String) -> void:
 await setup(kind)
 var cost:float=combat.Catalog.DATA[kind].cost
 var contacts:int=combat.contact_feedback_count
 check(combat.request_attack(),kind+" initial attack starts")
 check(combat.request_attack(),kind+" second press buffers in windup")
 check(combat.attack_id==started[0].attack_id and is_equal_approx(vitals.energy,275.0-cost),kind+" queue spends no stamina and creates no hit ID")
 var rejected:=0
 for i in 12:
  if not combat.request_attack():rejected+=1
 check(rejected==12,kind+" rapid requests cannot stack or refresh one-slot queue")
 var idle_gap:=false
 for i in 150:
  if started.size()>=2:break
  idle_gap=idle_gap or combat.phase=="idle"
  await ticks(1)
 check(started.size()==2 and not idle_gap and combat.phase=="windup",kind+" recovery links directly into a second windup")
 check(combat.combo_index==1 and combat.combo_chained and combat.combo_from_progress>=combat.COMBO_RECOVERY_LINK,kind+" second stroke carries source recovery progress")
 check(is_equal_approx(vitals.energy,275.0-cost*2.0),kind+" next cut pays its full stamina only when it starts")
 check(not combat.get_state().attack_buffered,kind+" successful link consumes queued press")
 await ticks(160)
 check(started.size()==2 and combat.phase=="idle" and combat.combo_index==0,kind+" finite pair ends without hidden third swing")
 check(combat.contact_feedback_count==contacts and is_zero_approx(combat._hitstop_remaining) and hits.is_empty(),kind+" whiff pair never invents hitstop or damage")
func test_edges_and_alternation() -> void:
 await setup()
 await same_tick_mouse_tap()
 check(started.size()==1,"Press-release between physics ticks preserves the attack edge")
 await same_tick_mouse_tap()
 check(await wait_started(2),"Fast same-tick click during swing buffers exactly one follow-up")
 await ticks(160)
 check(started.size()==2,"Captured physical edge does not duplicate polled held input")
 await setup()
 Input.action_press("melee_attack");await ticks(160)
 check(started.size()==1 and combat.phase=="idle","Held initial attack remains a single swing")
 release();await ticks(3)
 await press()
 Input.action_press("melee_attack")
 await ticks(180)
 check(started.size()==3 and combat.phase=="idle","Holding queued press gives exactly one follow-up, not auto-fire")
 release();await ticks(3)
 await setup()
 await press()
 for i in 8:await press()
 check(await wait_started(2),"Rapid real mouse edges produce one follow-up")
 # No old press may become an extra request after the queued cut starts.
 await ticks(160)
 check(started.size()==2,"Rapid input edges leave no hidden backlog")
 await setup()
 await press();await press()
 check(await wait_started(2),"Alternating fixture reaches second swing")
 await press()
 check(await wait_started(3),"A fresh press on second swing chains a third")
 check(started.size()==3 and started[0].combo_index==0 and started[1].combo_index==1 and started[2].combo_index==0,"Singlehand chain alternates authored first and second strokes")
 await ticks(160)
 check(started.size()==3 and combat.phase=="idle","Three deliberate presses produce exactly three swings")
func test_frame_rates() -> void:
 for kind in ["sword","axe"]:
  for hz in [30,60,120]:
   await setup(kind)
   combat.set_physics_process(false)
   combat.request_attack();combat.request_attack()
   # Explicit clock fixture: a long local hold must not age the input while
   # the rendered cut is stopped. Actual accepted contacts are tested below.
   combat._hitstop_remaining=1.2
   var stopped:=true
   for tick in hz:
    combat._physics_process(1.0/float(hz))
    stopped=stopped and combat.phase=="windup" and combat.progress==0.0
   check(stopped and combat.get_state().attack_buffered,kind+" local hold preserves buffered intent @"+str(hz))
   for tick in hz*4:combat._physics_process(1.0/float(hz))
   check(started.size()==2 and combat.phase=="idle" and not combat.get_state().attack_buffered,kind+" buffered pair completes exactly twice @"+str(hz))
   combat.set_physics_process(true)
func test_stamina() -> void:
 await setup()
 vitals.energy=22.0
 check(combat.request_attack() and not combat.request_attack(),"Empty remaining stamina rejects follow-up without overdraft")
 await ticks(160)
 check(started.size()==1 and is_zero_approx(vitals.energy),"Empty stamina never produces a free follow-up")
 await setup()
 check(combat.request_attack() and combat.request_attack(),"Stamina recheck fixture queues follow-up")
 vitals.energy=0.0
 await ticks(160)
 check(started.size()==1 and combat.phase=="idle" and not combat.get_state().attack_buffered,"Stamina lost before consume drops queue and finishes original recovery")
 vitals.energy=275.0;await ticks(90)
 check(started.size()==1,"Later stamina recovery cannot revive a discarded request")
func test_cancellations() -> void:
 await setup()
 combat.request_attack();combat.request_attack();combat.cancel_combat()
 await ticks(120)
 check(started.size()==1 and not combat.get_state().attack_buffered,"Explicit cancellation clears pending follow-up")
 check(combat.equip_weapon("axe"),"Weapon swap succeeds after cancellation")
 await ticks(100)
 check(started.size()==1 and combat.combo_index==0,"Weapon swap cannot inherit previous weapon's queue")
 await setup()
 combat.request_attack();combat.request_attack()
 check(not combat.equip_weapon("axe") and not combat.toggle_grip() and not combat.stow_weapon(),"Buffered attack preserves mid-swing equipment restrictions")
 var controls:Node=mission.get_node("FieldControls")
 controls.set_menu_open(true)
 check(combat.phase=="idle" and not combat.get_state().attack_buffered,"Opening menu immediately drops swing and queued input")
 Input.action_press("melee_attack");Input.action_press("aim");controls.set_menu_open(false)
 await ticks(120)
 check(started.size()==1 and combat.phase=="idle","Held menu input never leaks buffered attack on resume")
 release();await ticks(3)
 await press();await ticks(160)
 check(started.size()==2,"Fresh post-menu press is usable after button release")
 for mode in ["roll","push","interact","disabled"]:
  await setup()
  combat.request_attack();combat.request_attack()
  if mode=="roll":pc.state=PlayerController.State.ROLL
  elif mode=="push":pc.is_pushing=true
  elif mode=="interact":Input.action_press("interact")
  else:pc.input_enabled=false
  combat._physics_process(1.0/60.0)
  check(combat.phase=="idle" and not combat.get_state().attack_buffered,mode+" cancels swing and buffered continuation together")
  pc.state=PlayerController.State.GROUND;pc.is_pushing=false;pc.input_enabled=true;release()
  await ticks(90)
  check(started.size()==1,mode+" resume does not revive cancelled continuation")
func test_unchanged_modes() -> void:
 for config in [["spear",false]]:
  await setup(config[0],config[1])
  check(combat.request_attack() and not combat.request_attack(),str(config)+" retains single-swing rejection contract")
  await ticks(160)
  check(started.size()==1 and combat.phase=="idle",str(config)+" never enters onehand combo")
func test_live_pair(kind:String,expected_count:=2) -> void:
 await setup(kind,false,Vector3(3.2,0.04,13.9))
 var damage:int=combat.Catalog.DATA[kind].damage
 var feedback_before:int=combat.contact_feedback_count
 var hit_before:int=target.hit_count
 check(combat.request_attack() and combat.request_attack(),kind+" live pair starts and buffers")
 var clips:Dictionary={}
 var previous_phase:=""
 var previous_tip:=Vector3.ZERO
 var previous_base:=Vector3.ZERO
 var chain_tip_step:=0.0
 var chain_base_step:=0.0
 var body_synced:=true
 var third_queued:=false
 var windup_base_step:=0.0
 var windup_tip_step:=0.0
 for tick in 260:
  await ticks(1)
  if expected_count==3 and started.size()==2 and not third_queued:
   check(combat.request_attack(),kind+" third deliberate press queues return cut")
   third_queued=true
  var current_tip:Vector3=combat.pose.get_weapon_tip_world()
  var current_base:Vector3=combat.pose.get_weapon_base_world()
  if previous_phase=="windup" and combat.phase=="windup" and combat.combo_chained:
   windup_tip_step=maxf(windup_tip_step,current_tip.distance_to(previous_tip))
   windup_base_step=maxf(windup_base_step,current_base.distance_to(previous_base))
  if previous_phase=="recovery" and combat.phase=="windup" and combat.combo_chained:
   chain_tip_step=maxf(chain_tip_step,current_tip.distance_to(previous_tip))
   chain_base_step=maxf(chain_base_step,current_base.distance_to(previous_base))
  if combat.phase=="attack":
   clips[combat.combo_index]=combat.pose.source_clip
   var body:Node=pc.get_node("Model").melee_body
   body_synced=body_synced and body.current_clip==combat.pose.source_clip and absf(body.sample_time-combat.pose.source_time)<0.00001
  previous_phase=combat.phase;previous_tip=current_tip;previous_base=current_base
 check(body_synced,kind+" arms and body use the same authored source clock")
 check(chain_base_step<0.08 and chain_tip_step<0.20,kind+" chained recovery does not snap back to an idle pose","base=%.5fm tip=%.5fm"%[chain_base_step,chain_tip_step])
 check(windup_base_step<0.22 and windup_tip_step<0.45,kind+" chained loading has no doubled carry-fade acceleration","base=%.5fm tip=%.5fm"%[windup_base_step,windup_tip_step])
 check(started.size()==expected_count and target.hit_count==hit_before+expected_count and hits.size()==expected_count,kind+" live animated chain lands exactly once per stroke","expected=%d hits=%d events=%d"%[expected_count,target.hit_count-hit_before,hits.size()])
 check(target.health==target.max_health-damage*expected_count,kind+" contacts apply exactly the canonical damage per stroke")
 var unique_ids:Dictionary={}
 for hit in hits:unique_ids[hit.attack_id]=true
 check(unique_ids.size()==expected_count and combat.contact_feedback_count==feedback_before+expected_count,kind+" separate accepted IDs each receive one contact response")
 check(clips.has(0) and clips.has(1) and clips[0]!=clips[1],kind+" second swing uses a genuinely distinct source animation",str(clips))
func test_wall() -> void:
 await setup("sword",false,Vector3(3.2,0.04,13.9))
 combat.request_attack();combat.request_attack()
 var hit_before:int=target.hit_count
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.position=Vector3(3.2,1.0,14.52)
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(3.0,2.0,0.12);collision.shape=shape;wall.add_child(collision);mission.add_child(wall)
 var wall_seen:=false
 for i in 120:
  await ticks(1)
  if combat.last_event=="world_contact":
   wall_seen=true
   check(not combat.request_attack(),"World collision cannot buffer another cut during its interrupted recovery")
   break
 check(wall_seen and not combat.get_state().attack_buffered,"Actual swept wall contact discards queued continuation")
 await ticks(130)
 check(started.size()==1 and target.hit_count==hit_before and hits.is_empty(),"World collision blocks damage and never chains through the obstacle")
 wall.queue_free();await ticks(3)
func test_death_and_restart() -> void:
 await setup()
 combat.request_attack();combat.request_attack()
 vitals.apply_combat_damage(vitals.health)
 combat._physics_process(1.0/60.0)
 check(combat.phase=="idle" and not combat.get_state().attack_buffered and not combat.request_attack(),"Death clears queued attacks and rejects new attacks")
 mission.restart_run();await ticks(15)
 check(combat.attack_id==0 and combat.combo_index==0 and combat.main_hand=="" and not combat.get_state().attack_buffered,"Redeploy resets inventory, IDs and combo state")
func run() -> void:
 Engine.physics_ticks_per_second=60
 node_added.connect(added)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;pc=mission.player;vitals=mission.get_node("FieldVitals");target=combat.training_targets[0]
 combat.combat_event.connect(event)
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 vitals.recovery_per_second=0.0 # Exact cost fixtures, no timing-dependent regeneration.
 await ticks(10)
 for pickup in combat.targets:combat.pickup_from(pickup)
 combat.stow_weapon("off")
 for kind in ["sword","axe"]:await test_bounded_pair(kind)
 await test_edges_and_alternation()
 await test_frame_rates()
 await test_stamina()
 await test_cancellations()
 await test_unchanged_modes()
 for kind in ["sword","axe"]:
  await test_live_pair(kind)
  await test_live_pair(kind,3)
 await test_wall()
 await test_death_and_restart()
 check(audio_created==0,"No audio sources across chained hits, misses, wall or cancellation")
 print("RESULT|MELEE_COMBO|passed=%d|failed=%d"%[passed,failed])
 quit(1 if failed else 0)
