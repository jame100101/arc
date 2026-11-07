extends SceneTree
var mission
var combat
var pc
var model
var rows:Array=[]
var arm_edge:=false
var fired:=false
var previous_mode:=""
var out:="/tmp/passive_timer_edge.json"
var frame:=0
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label)
func xf(t:Transform3D)->Array:return [t.basis.x,t.basis.y,t.basis.z,t.origin]
func serial(t:Transform3D)->Array:
 var z:Array=[]
 for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:z.append([v.x,v.y,v.z])
 return z
func ticks(n:int):
 for i in n:
  await physics_frame
  await process_frame
func tap_mouse():
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;Input.parse_input_event(e)
func tap_jump():
 for down in [true,false]:
  var e:=InputEventKey.new();e.physical_keycode=KEY_SPACE;e.pressed=down;Input.parse_input_event(e)
func capture():
 frame+=1
 var h=model.melee_pose._dual_pose
 var mode:String=h._mode
 var row={"frame":frame,"phase":combat.phase,"p":combat.progress,"combo":combat.combo_index,"state":int(pc.state),"anim_state":model.anim_state,"mode":mode,"ready":model.melee_pose.is_dual_combat_ready(),"timer":h._normal_passive_time.duplicate(),"edge_fired":fired,"right":serial(model.melee_pose.weapon.transform),"left":serial(model.melee_pose.off_weapon.transform)}
 rows.append(row)
 # Press on the exact completed return update, before an ordinary normal
 # idle update can clear the cached passive clock. Uses physical input.
 if arm_edge and not fired and mode=="combat" and previous_mode=="held_return" and row.ready:
  fired=true
  row["input_edge"]=true
  tap_mouse()
 previous_mode=mode
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 Engine.physics_ticks_per_second=60
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;pc=mission.player;model=pc.get_node("Model")
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 await ticks(12)
 for item in combat.targets:
  if item.weapon in ["sword","sword_off"]:combat.pickup_from(item)
 combat.toggle_grip();pc.teleport(Vector3(0,0.04,3),0)
 model.melee_pose.modification_processed.connect(capture)
 for i in 240:
  if model.melee_pose.is_dual_combat_ready() and combat._can_act():break
  await ticks(1)
 check(model.melee_pose.is_dual_combat_ready(),"Initial real dual equipment ready")
 tap_mouse()
 var recovery:=false
 for i in 120:
  await ticks(1)
  if combat.phase=="recovery":recovery=true;break
 check(recovery,"First physical attack reaches recovery")
 var before:Dictionary=model.melee_pose._dual_pose._normal_passive_time.duplicate()
 check(float(before.l)>0.14,"Inactive left clock is populated before interruption")
 tap_jump();arm_edge=true
 for i in 240:
  await ticks(1)
  if fired and combat.phase=="attack":break
 check(rows.any(func(r):return r.anim_state in ["jump","air"]),"Physical jump interrupts the recovery")
 check(fired,"Physical attack injected at exact completed held-return readiness edge")
 var first:Dictionary={}
 for r in rows:
  if r.edge_fired and r.phase=="windup" and r.mode=="combat":first=r;break
 check(not first.is_empty(),"Fresh normal windup occurs after edge press")
 check(not first.is_empty() and float(first.timer.l)<=1.0/60.0+0.00001,"New passive lifetime starts at one update rather than stale elapsed time")
 var f:=FileAccess.open(out,FileAccess.WRITE);f.store_string(JSON.stringify({"passed":passed,"failed":failed,"before_interruption":before,"first_windup":first,"rows":rows,"helper_sha256":FileAccess.get_sha256("res://scripts/player/melee_dual_sword_pose.gd")}));f.close()
 print("RESULT|PASSIVE_TIMER_EDGE|passed=%d|failed=%d|out=%s"%[passed,failed,out]);quit(1 if failed else 0)
