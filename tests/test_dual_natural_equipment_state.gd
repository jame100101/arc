extends "res://tests/test_dual_sword_readiness.gd"
## Focused candidate-only evidence. Ordinary inventory visibility convention,
## not a back draw. Existing visible swords may not be hidden during actions.
var trace:Array=[]
var capture:=false
func key(code:Key):
 for down in [true,false]:
  var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;Input.parse_input_event(e)
func reset_case():
 case_index+=1;current_case="visibility_%d"%case_index
 capture=false;release();combat.cancel_combat();vitals.reset_for_run();mission.completed=false;pc.input_enabled=true
 pc.teleport(Vector3(3.2,.04,11.0),PI);pc.get_node("CameraRig").yaw=PI
 # Teleport explicitly enters AIR. Wait for ordinary hotkey authority first.
 for i in 120:
  if combat._can_act():break
  await ticks(1)
 key(KEY_F);await ticks(45)
 check(combat.main_hand=="" and combat.off_hand=="", "Reset uses real grounded F and verifies both slots empty")
 trace.clear();started.clear()
func verify(label:String,both_new:bool):
 var edges:={"r":0,"l":0};var contact:=true;var never_hidden:=true;var pending_safe:=true
 for i in trace.size():
  var row:Dictionary=trace[i]
  if row.dual and not (row.hands.r.visible and row.hands.l.visible):pending_safe=pending_safe and not row.ready
  for side in ["r","l"]:
   if row.dual and row.hands[side].visible:contact=contact and row.hands[side].error<0.003 and row.hands[side].axis<0.001
   if i==0:continue
   var old:Dictionary=trace[i-1]
   if row.hands[side].visible and not old.hands[side].visible:edges[side]+=1
   if old.hands[side].visible and not row.hands[side].visible:never_hidden=false
 check(contact,label+" every visible sword follows its actual own palm and axis")
 check(never_hidden,label+" no previously visible sword is hidden")
 check(pending_safe,label+" public readiness stays false while any new item is pending")
 check(edges.l==1 and edges.r==(1 if both_new else 0),label+" expected inventory visibility edges only",str(edges))
 check(pose.is_dual_combat_ready(),label+" reaches real readiness within bounded capture")
 extra_invariants(label)
func original_cases():
 Engine.physics_ticks_per_second=60
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;pc=mission.player;vitals=mission.get_node("FieldVitals");model=pc.get_node("Model");pose=model.melee_pose;target=combat.training_targets[0]
 model.push_hand_pose.modification_processed.connect(source_output)
 pose.modification_processed.connect(final_output);combat.combat_event.connect(events);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 await ticks(15)
 for item in combat.targets:combat.pickup_from(item)
 await reset_case();capture=true;await ticks(2);key(KEY_5);await ticks(2)
 check(combat.main_hand=="" and combat.off_hand=="", "Negative control:5 cannot invent its required main sword")
 key(KEY_1);key(KEY_5);await ticks(100);verify("Fresh two-new-item equip",true)
 await reset_case();key(KEY_1);await ticks(45);capture=true;await ticks(2);key(KEY_X);await ticks(7);tap(MOUSE_BUTTON_LEFT);await ticks(1);key(KEY_V);await ticks(160);verify("Pending first-X interrupted by real roll",false)
 check(started.is_empty(),"Real roll cancels pending attack and never resurrects it after receive")
 await reset_case();capture=true;await ticks(2);key(KEY_V);await ticks(5);key(KEY_5);await ticks(2)
 check(pc.state==PlayerController.State.ROLL and combat.main_hand=="" and combat.off_hand=="", "Negative control:weapon hotkeys stay blocked during native roll")
 # Explicit inventory API setup is allowed during protected motion. This is
 # distinct from the deliberately blocked combat-hotkey route above.
 check(combat.equip_weapon("sword") and combat.equip_weapon("sword_off"), "Both-new protected selection uses declared inventory API fixture")
 await ticks(160);verify("Both items selected during original unarmed roll",true)
 await reset_case();key(KEY_1);await ticks(45);capture=true;await ticks(2);key(KEY_X);await ticks(7);key(KEY_4);await ticks(90)
 var left_ever_visible:=false
 for row in trace:left_ever_visible=left_ever_visible or row.hands.l.visible
 check(not left_ever_visible and not combat.dual_wield,"Shield cancellation never exposes the pending left sword")
 check(not pose.is_dual_combat_ready() and started.is_empty(),"Pending shield cancellation leaves no stale dual readiness or attack")
var source_poses:Array[Transform3D]=[]
var material_refs:Dictionary={}
var current_case:=""
var case_index:=0
var frame_output:FileAccess
func release():
 for action in ["melee_attack","melee_attack_left","aim","interact","jump","roll","move_forward","sprint","crouch"]:Input.action_release(action)
func source_output():
 source_poses.clear()
 for i in model.skeleton.get_bone_count():source_poses.append(model.skeleton.get_bone_global_pose(i))
func upper_bone(name:String)->bool:
 for prefix in ["clavicle","upperarm","lowerarm","hand","thumb","index","middle","ring","pinky"]:
  if name.begins_with(prefix):return true
 return false
func pose_difference(a:Transform3D,b:Transform3D)->float:
 return maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))))
# Relative quaternion atan2 is stable at zero; angle_to can report ~.0012 rad
# for identical float32 bases. The strict failing observation is retained.
func stable_rotation_error(a:Basis,b:Basis)->float:
 var q:=a.orthonormalized().get_rotation_quaternion().normalized().inverse()*b.orthonormalized().get_rotation_quaternion().normalized()
 return 2.0*atan2(Vector3(q.x,q.y,q.z).length(),absf(q.w))
func closed_finger_error(side:String)->float:
 var error:=0.0
 for finger in ["thumb","index","middle","ring","pinky"]:
  for joint in 3:
   var bone:=model.skeleton.find_bone(finger+"_%02d_"%(joint+1)+side)
   var angle:float=([0.36,0.64,0.64] if finger=="thumb" else [1.02,1.30,0.92])[joint]
   var expected:=model.skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle)
   error=maxf(error,expected.angle_to(model.skeleton.get_bone_pose_rotation(bone)))
 return error
func material_state(weapon:Node3D)->Dictionary:
 var minimum:=1.0;var maximum:=0.0;var same:=true;var count:=0
 if not is_instance_valid(weapon):return {"min_alpha":0.0,"max_alpha":0.0,"restored":true,"count":0}
 for child in weapon.find_children("*","MeshInstance3D",true,false):
  var mesh:=child as MeshInstance3D
  if mesh.material_override is StandardMaterial3D:
   var mat:=mesh.material_override as StandardMaterial3D
   minimum=minf(minimum,mat.albedo_color.a);maximum=maxf(maximum,mat.albedo_color.a);count+=1
   if material_refs.has(mesh.get_instance_id()):same=same and mat==material_refs[mesh.get_instance_id()].material
 return {"min_alpha":minimum,"max_alpha":maximum,"restored":same,"count":count}
func remember_materials():
 material_refs.clear()
 for weapon in [pose.weapon,pose.off_weapon]:
  if not is_instance_valid(weapon):continue
  for child in weapon.find_children("*","MeshInstance3D",true,false):
   material_refs[child.get_instance_id()]={"mesh":child,"material":child.material_override}
func restored_materials()->bool:
 for entry in material_refs.values():
  if is_instance_valid(entry.mesh) and entry.mesh.material_override!=entry.material:return false
 return true
func final_output():
 if not capture:return
 var body_error:=0.0;var arm_error:=0.0
 if source_poses.size()==model.skeleton.get_bone_count():
  for i in source_poses.size():
   var error:=pose_difference(source_poses[i],model.skeleton.get_bone_global_pose(i))
   if upper_bone(str(model.skeleton.get_bone_name(i))):arm_error=maxf(arm_error,error)
   else:body_error=maxf(body_error,error)
 var support:=model.anim_state in ["vault","mantle"] or pc.is_pushing or model.hand_ik_weight>0.01 or model.push_w>0.01
 var row:={"case":current_case,"frame":Engine.get_physics_frames(),"ready":pose.is_dual_combat_ready(),"dual":pose.dual_wield,"state":pc.get_state_name(),"animation":model.anim_state,"support":support,"is_pushing":pc.is_pushing,"hand_ik_weight":model.hand_ik_weight,"push_w":model.push_w,"health":vitals.health,"phase":combat.phase,"attack_id":combat.attack_id,"hits":combat.hit_count,"target_hits":target.hit_count,"body_error":body_error,"arm_error":arm_error,"source_time":pose.source_time,"hands":{}}
 for side in ["r","l"]:
  var weapon:Node3D=pose.weapon if side=="r" else pose.off_weapon
  var visible:bool=is_instance_valid(weapon) and weapon.is_visible_in_tree()
  var actual:Transform3D=pose._pose_from_source_hand(model.skeleton,side)
  var materials:=material_state(weapon)
  row.hands[side]={"visible":visible,"displayed":visible and materials.max_alpha>0.000001,"error":actual.origin.distance_to(weapon.transform.origin) if visible else -1.0,"axis":stable_rotation_error(actual.basis,weapon.transform.basis) if visible else -1.0,"axis_angle_to_raw":actual.basis.get_rotation_quaternion().angle_to(weapon.transform.basis.get_rotation_quaternion()) if visible else -1.0,"finger_error":closed_finger_error(side),"materials":materials}
 row["acquisition"]=pose._dual_pose.acquisition_state()
 trace.append(row)
 if frame_output:frame_output.store_line(JSON.stringify(row))
func extra_invariants(label:String,allow_display_stow:=false):
 var closed:=true;var edges:=0;var hidden_safe:=true;var ready_visible:=true;var roll_error:=0.0;var roll_samples:=0;var first_id:int=trace[0].attack_id if not trace.is_empty() else combat.attack_id;var first_hits:int=trace[0].hits if not trace.is_empty() else combat.hit_count
 for i in trace.size():
  var row:Dictionary=trace[i]
  if row.animation=="roll":roll_samples+=1;roll_error=maxf(roll_error,row.body_error)
  var both:bool=row.hands.r.displayed and row.hands.l.displayed
  if row.dual and not both:hidden_safe=hidden_safe and not row.ready and row.phase=="idle" and row.attack_id==first_id and row.hits==first_hits
  if row.ready:ready_visible=ready_visible and both and row.hands.r.materials.min_alpha>=0.99999 and row.hands.l.materials.min_alpha>=0.99999
  for side in ["r","l"]:
   if i>0 and row.dual and row.hands[side].displayed and not trace[i-1].hands[side].displayed:
    edges+=1;closed=closed and row.hands[side].error<0.003 and row.hands[side].axis<0.001 and row.hands[side].finger_error<0.001
 check(closed and edges>0,label+" first actual display has aligned own palm and independently closed fingers",str(edges))
 check(hidden_safe and ready_visible,label+" hidden/pending items never authorize attacks, damage or early readiness")
 if roll_samples>0:check(roll_error<0.00001,label+" original non-arm roll body remains exact",str({"samples":roll_samples,"error":roll_error}))
func box_body(position:Vector3,size:Vector3)->StaticBody3D:
 var body:=StaticBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box;body.add_child(shape);mission.add_child(body);body.position=position;return body
func ready_at(position:Vector3,yaw:=0.0):
 await reset_case();key(KEY_1);await ticks(45);key(KEY_X);await ticks(100)
 capture=false;pc.teleport(position,yaw);pc.get_node("CameraRig").yaw=yaw
 for i in 240:
  if combat._can_act() and pose.is_dual_combat_ready():break
  await ticks(1)
 check(pose.is_dual_combat_ready(),"Setup reaches real dual readiness without assigning a flag")
 remember_materials();trace.clear();capture=true;await ticks(2)
func begin_support(kind:String)->bool:
 if kind=="push":
  var crate:RigidBody3D=mission._push_crate
  await ready_at(crate.global_position+Vector3(0,0.04-crate.global_position.y,1.55))
 else:await ready_at(Vector3(1010 if kind=="vault" else 1020,0.04,-3 if kind=="vault" else -5))
 current_case="support_"+kind
 Input.action_press("move_forward")
 if kind!="push":
  await ticks(38 if kind=="vault" else 24);Input.action_press("jump");await ticks(6);Input.action_release("jump")
 var triggered:=false;var hidden:=false
 for i in 180:
  if not trace.is_empty():
   var row:Dictionary=trace[-1]
   triggered=triggered or bool(row.support)
   if triggered and not row.hands.r.displayed and not row.hands.l.displayed:hidden=true;break
  await ticks(1)
 check(triggered and hidden,current_case+" actual support triggers temporary full display stow")
 return triggered and hidden
func finish_support(interrupt:=""):
 release()
 if interrupt!="":
  for i in 180:
   if combat._can_act():break
   await ticks(1)
  Input.action_press(interrupt);await ticks(2);Input.action_release(interrupt)
 for i in 300:
  if combat._can_act() and pose.is_dual_combat_ready():break
  await ticks(1)
 await ticks(3)
func support_case(kind:String,interrupt:=""):
 await begin_support(kind)
 current_case="support_"+kind+("_to_"+interrupt if interrupt!="" else "")
 var items:Array=combat.items.duplicate(true);var id:int=combat.attack_id;var hits_before:int=target.hit_count
 check(not combat.request_attack("l") and combat.attack_id==id,current_case+" hidden support rejects attack authority")
 combat._attack_spec={"damage":95}
 combat._sweep(target.global_position+Vector3(0,1.15,-0.5),target.global_position+Vector3(0,1.15,0.5))
 check(target.hit_count==hits_before,current_case+" hidden display cannot damage real target via sweep")
 await finish_support(interrupt);capture=false
 var support_samples:=0;var exact_source_samples:=0;var source_error:=0.0;var saw_interrupt:=interrupt==""
 for row in trace:
  if row.support:support_samples+=1
  if row.support and not row.hands.r.displayed and not row.hands.l.displayed and row.acquisition.mode=="climb_display" and row.source_time>=0.24:
   exact_source_samples+=1;source_error=maxf(source_error,row.arm_error)
  if (interrupt=="roll" and row.state=="ROLL") or (interrupt=="jump" and row.state=="AIR"):saw_interrupt=true
 check(exact_source_samples>0 and source_error<0.00001,current_case+" hidden settled hands retain original source support pose",str({"samples":exact_source_samples,"error":source_error}))
 check(saw_interrupt and pose.is_dual_combat_ready() and combat.items==items,current_case+" restores display after native action with inventory unchanged")
 check(restored_materials(),current_case+" restores exact original material resources")
 extra_invariants(current_case,true)
func wall_negative():
 await ready_at(Vector3(1000,0.04,5));current_case="ordinary_wall_proximity"
 var wall:=box_body(pc.global_position+pc.get_facing_forward()*0.85+Vector3.UP*1.25,Vector3(2,2.5,0.12))
 await ticks(45);capture=false
 var all_shown:=true;var actual_support:=false;var obscured:bool=combat.obstructed
 for row in trace:
  all_shown=all_shown and row.hands.r.displayed and row.hands.l.displayed and row.hands.r.materials.min_alpha>=0.99999 and row.hands.l.materials.min_alpha>=0.99999
  actual_support=actual_support or row.support
 check(obscured and not actual_support,"Wall negative control is ordinary obstruction, not active hand support")
 check(all_shown and restored_materials(),"Ordinary nearby wall never conceals existing swords")
 wall.queue_free();await ticks(3)
func support_cancel(reason:String):
 await begin_support("push");current_case="hidden_cancel_"+reason
 var id:int=combat.attack_id;var accepted:=true
 match reason:
  "offhand":accepted=combat.stow_weapon("off")
  "shield":accepted=combat.equip_weapon("shield")
  "switch":accepted=combat.equip_weapon("axe")
  "death":vitals.apply_combat_damage(vitals.health)
  "menu":mission.get_node("FieldControls").set_menu_open(true);await ticks(4);mission.get_node("FieldControls").set_menu_open(false)
  "interact":Input.action_press("interact");await ticks(3);Input.action_release("interact")
 check(accepted,current_case+" accepts requested cancellation")
 release()
 if reason in ["menu","interact"]:await finish_support()
 else:await ticks(120)
 capture=false
 check(combat.attack_id==id and combat.phase=="idle" and not combat.get_state().attack_buffered,current_case+" does not resurrect combat")
 check(restored_materials(),current_case+" restores original material resources even after hidden cancellation")
 if reason in ["offhand","shield","switch"]:check(not pose.dual_wield and not pose.is_dual_combat_ready() and not pose.off_weapon.visible,current_case+" has no stale left sword or dual readiness")
 elif reason=="death":check(not pose.equipment_visible and not pose.is_dual_combat_ready(),current_case+" death clears visible gear and readiness by authority update")
 else:check(pose.is_dual_combat_ready(),current_case+" can regain real grip after cancelled input")
 vitals.reset_for_run();await ticks(4)
func received_item_roll(after_ready:bool):
 await reset_case();key(KEY_1);await ticks(45)
 current_case="roll_after_settled_equip" if after_ready else "roll_after_actual_receive"
 trace.clear();capture=true;await ticks(2);key(KEY_X)
 var received:=false
 for i in 180:
  if not trace.is_empty() and trace[-1].hands.l.displayed and (not after_ready or pose.is_dual_combat_ready()):received=true;break
  await ticks(1)
 check(received and (pose.is_dual_combat_ready() if after_ready else not pose.is_dual_combat_ready()),current_case+" starts from the actual requested ownership stage")
 key(KEY_V);await ticks(140)
 verify(current_case,false)
 capture=false
func run():
 var output:=OS.get_environment("NATURAL_STATE_OUTPUT")
 if output!="":frame_output=FileAccess.open(output+"/observed.jsonl",FileAccess.WRITE)
 check(stable_rotation_error(Basis.IDENTITY,Basis(Vector3.UP,0.0009))<0.001,"Angular metric accepts actual error below unchanged .001-rad threshold")
 check(stable_rotation_error(Basis.IDENTITY,Basis(Vector3.UP,0.0011))>0.001,"Angular metric rejects actual error above unchanged .001-rad threshold")
 await original_cases()
 await received_item_roll(false)
 await received_item_roll(true)
 box_body(Vector3(1000,-0.25,-10),Vector3(70,0.5,90))
 box_body(Vector3(1010,0.45,-6.15),Vector3(5,0.9,0.3))
 box_body(Vector3(1020,0.75,-7.5),Vector3(5,1.5,3))
 await wall_negative()
 for kind in ["vault","mantle","push"]:await support_case(kind)
 await support_case("vault","roll")
 await support_case("mantle","jump")
 for reason in ["offhand","shield","switch","death","menu","interact"]:await support_cancel(reason)
 print("RESULT|NATURAL_EQUIPMENT_STATE|passed=%d|failed=%d"%[passed,failed]);quit(1 if failed else 0)
