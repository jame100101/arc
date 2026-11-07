extends SceneTree
## Animated dual blades against the real training collider. Pickups/teleport
## establish the scene; all four strokes start through physical mouse edges.
var mission:Node3D
var combat:Node3D
var pc:PlayerController
var vitals:FieldVitals
var target:StaticBody3D
var started:Array[Dictionary]=[]
var hits:Array[Dictionary]=[]
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String,detail:=""):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label+"|"+detail)
func ticks(n:int):
 for i in n:
  await physics_frame
  await process_frame
func tap():
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;Input.parse_input_event(e)
 await ticks(1)
func run():
 Engine.physics_ticks_per_second=60
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;pc=mission.player;vitals=mission.get_node("FieldVitals");target=combat.training_targets[0]
 vitals.recovery_per_second=0.0;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 combat.combat_event.connect(func(e):
  if e.event=="attack_started":started.append(e.duplicate(true))
  elif e.event=="hit":hits.append(e.duplicate(true)))
 await ticks(10)
 for pickup in combat.targets:
  if pickup.weapon in ["sword","sword_off"]:combat.pickup_from(pickup)
 combat.toggle_grip();pc.teleport(Vector3(3.2,0.04,13.9),PI);pc.get_node("CameraRig").yaw=PI
 # A chain starts after draw acquisition. Early press buffering has its own
 # actual-runtime regression in test_dual_sword_readiness.gd.
 for i in 180:
  if combat.pose.is_dual_combat_ready() and combat._can_act():break
  await ticks(1)
 check(combat.pose.is_dual_combat_ready() and combat._can_act(),"Actual dual-hilt acquisition completes before live chain")
 check(combat.dual_wield and combat.pose.dual_wield,"Both independent blades equipped before physical input")
 var before:int=target.hit_count
 var contacts:int=combat.contact_feedback_count
 var clips:Dictionary={}
 var body_synced:=true
 var finite:=true
 var idle_gap:=false
 var last_started:=0
 var ids:Dictionary={}
 await tap()
 for i in 380:
  if started.size()>last_started and started.size()<4:
   last_started=started.size();await tap()
  if started.size()<4 and combat.phase=="idle":idle_gap=true
  if combat.phase=="attack":
   clips[combat.combo_index]=combat.pose.source_clip
   var body:Node=pc.get_node("Model").melee_body
   # Public source clip includes mirrored-side diagnostic suffix in dual mode.
   body_synced=body_synced and absf(body.sample_time-combat.pose.source_time)<0.00001
  for side in ["r","l"]:
   finite=finite and combat.pose.get_weapon_base_world(side).is_finite() and combat.pose.get_weapon_tip_world(side).is_finite()
  await ticks(1)
 for hit in hits:ids[hit.attack_id]=true
 check(started.size()==4 and not idle_gap,"Four physical clicks produce continuous four-stroke dual chain",str(started))
 check(target.hit_count==before+4 and hits.size()==4,"Every animated blade stroke hits real target exactly once",str(hits))
 check(target.health==target.max_health-380,"Four actual contacts apply 4 × original 95 damage",str(target.health))
 check(ids.size()==4 and combat.contact_feedback_count==contacts+4,"Each real stroke has a separate hit ID and accepted contact response")
 var sides:Array=[]
 for hit in hits:sides.append(hit.attack_hand)
 check(sides==["r","l","r","l"],"Real collision events come from the corresponding alternating hand",str(sides))
 check(clips.size()==4 and clips[0]!=clips[1] and clips[0]!=clips[2] and clips[1]!=clips[3],"Four stroke identities include distinct A/B and left/right source motion",str(clips))
 check(body_synced and finite,"Both blades remain finite and body shares the contact-aware attack clock")
 check(combat.phase=="idle" and not combat.get_state().attack_buffered,"Four-stroke live chain ends in stable idle without hidden attacks")
 print("RESULT|DUAL_SWORD_LIVE_SWEEP|passed=%d|failed=%d"%[passed,failed]);quit(1 if failed else 0)
