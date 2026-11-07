extends SceneTree
## Read-only presentation harness around real field_run + normal InputEvent routing.
## Teleports, full armor and camera framing are disclosed fixtures. No animation seeks.
var mission:Node3D
var model:Node3D
var camera:Camera3D
var title:Label
var detail:Label
var out:="/tmp/retained-actions"
var frame:=0
var segment:="setup"
var rows:Array=[]
var inputs:Array=[]
var events:Array=[]
var checks:Array=[]
var failed:=0
var use_review:=true
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 run.call_deferred()
func check(ok:bool,message:String):
 checks.append({"passed":ok,"check":message})
 if not ok:failed+=1
 print(("PASS|" if ok else "FAIL|")+message)
func press(code:Key,down:bool):
 var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=down
 Input.parse_input_event(event);inputs.append({"frame":frame,"key":OS.get_keycode_string(code),"down":down,"segment":segment})
func mouse(down:bool):
 var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
 Input.parse_input_event(event);inputs.append({"frame":frame,"button":"LMB","down":down,"segment":segment})
func release():
 for code in [KEY_W,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_V,KEY_E,KEY_F,KEY_Z]:press(code,false)
 mouse(false)
func tick(count:int):
 for i in count:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
  frame+=1
  var m:Node=mission.melee
  var p:Node=mission.player
  rows.append({"frame":frame,"segment":segment,"state":p.get_state_name(),"animation":model.anim_state,"speed":p.get_horizontal_speed(),"crouched":p.is_crouched,"position":[p.global_position.x,p.global_position.y,p.global_position.z],"main_hand":m.main_hand,"off_hand":m.off_hand,"dual":m.dual_wield,"phase":m.phase,"attack_id":m.attack_id,"combo_index":m.combo_index,"hits":m.hit_count,"source_clip":m.pose.source_clip,"source_time":m.pose.source_time,"energy":mission.get_node("FieldVitals").energy})
  detail.text="%s | %s | %s | hits %d | time %.1f s"%[p.get_state_name(),model.anim_state,m.phase,m.hit_count,frame/60.0]
  if use_review:
   var center:Vector3=p.global_position+Vector3.UP*0.95+Vector3(0,0,0.25)
   var offset:=Vector3(-4.4,1.1,1.8) if segment!="climb" else Vector3(3.8,1.8,3.2)
   camera.global_position=center+offset;camera.look_at(center)
func key(code:Key,count:=2):
 press(code,true);await tick(count);press(code,false);await tick(2)
func click():
 mouse(true);await tick(2);mouse(false);await tick(2)
func begin(name:String,caption:String):
 segment=name;title.text=caption
func settle(at:Vector3,yaw:=0.0):
 release();mission.player.teleport(at,yaw);mission.player.get_node("CameraRig").snap_to_target(yaw);await tick(24)
func seen(name:String,state:String)->bool:
 for row in rows:
  if row.segment==name and row.state==state:return true
 return false
func run():
 DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 model=mission.player.get_node("Model");Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 mission.melee.combat_event.connect(func(event:Dictionary):
  var copy:=event.duplicate();copy["capture_frame"]=frame;copy["segment"]=segment;events.append(copy))
 camera=Camera3D.new();mission.add_child(camera);camera.fov=48;camera.current=true;mission.player.get_node("CameraRig").get_camera().current=false
 camera.global_position=mission.player.global_position+Vector3(-4.4,2.05,2.05);camera.look_at(mission.player.global_position+Vector3(0,0.95,0.25))
 var layer:=CanvasLayer.new();layer.layer=80;root.add_child(layer)
 var bg:=ColorRect.new();layer.add_child(bg);bg.position=Vector2(185,6);bg.size=Vector2(1085,78);bg.color=Color(0.02,0.04,0.05,0.93);bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
 title=Label.new();layer.add_child(title);title.position=Vector2(195,12);title.add_theme_font_size_override("font_size",21)
 detail=Label.new();layer.add_child(detail);detail.position=Vector2(195,42);detail.add_theme_font_size_override("font_size",18)
 var foot_bg:=ColorRect.new();layer.add_child(foot_bg);foot_bg.position=Vector2(0,664);foot_bg.size=Vector2(1280,56);foot_bg.color=Color(0.02,0.04,0.05,0.96);foot_bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var foot:=Label.new();layer.add_child(foot);foot.position=Vector2(15,670);foot.add_theme_font_size_override("font_size",16)
 foot.text="SCRIPTED INPUT / REAL GAME SCENE / NORMAL SPEED / SILENT\nFixtures: start positions, full armor, review camera. No animation seeks or injected damage."
 begin("pickup","SWORD REVIEW | NORMAL E SWORD PICKUP")
 await tick(20)
 for slot in mission.armor.equipment:
  mission.armor.equipment[slot].equipped=true;mission.armor.equipment[slot].durability=mission.armor.Catalog.DATA[slot].max_durability;mission.armor.visuals[slot].visible=true
 var item:Dictionary={}
 for candidate in mission.melee.targets:
  if candidate.weapon=="sword":item=candidate;break
 check(not item.is_empty(),"Sword pickup exists")
 if item.is_empty():quit(3);return
 await settle(Vector3(item.point.x,0.04,item.point.z-1.2),PI)
 await key(KEY_E,84);await tick(18)
 check(mission.melee.main_hand=="sword" and not mission.melee.dual_wield,"Normal E pickup equips single sword")
 begin("sword_miss","SWORD MISS | SINGLE CUT | NORMAL SPEED")
 await settle(Vector3(-2,0.04,13.9),PI);await tick(30)
 var attack_start:int=mission.melee.attack_id;var hit_start:int=mission.melee.hit_count
 await click();await tick(150)
 check(mission.melee.attack_id==attack_start+1 and mission.melee.hit_count==hit_start,"One sword miss without a target hit")
 begin("sword_hit","SWORD HIT | SINGLE CUT | REAL CONTACT")
 await settle(Vector3(3.2,0.04,13.9),PI);await tick(30)
 attack_start=mission.melee.attack_id;hit_start=mission.melee.hit_count
 await click();await tick(150)
 check(mission.melee.attack_id==attack_start+1 and mission.melee.hit_count==hit_start+1,"One sword cut with actual swept hit")
 begin("sword_combo","SWORD COMBO | A / B CUTS | REAL CONTACT")
 await settle(Vector3(3.2,0.04,13.9),PI);await tick(30)
 attack_start=mission.melee.attack_id;hit_start=mission.melee.hit_count
 await click();await click();await tick(210)
 check(mission.melee.attack_id==attack_start+2,"Exactly two combo attacks")
 check(mission.melee.hit_count==hit_start+2,"Two actual swept target hits")
 begin("moving_strike","MOVING STRIKE | W + LMB | NORMAL CONTROLLER")
 await settle(Vector3(0,0.04,10),0);await tick(30)
 press(KEY_W,true);await tick(20);await click();await tick(110);release();await tick(30)
 begin("stow","F UNEQUIP | ORIGINAL EMPTY-HAND LOCOMOTION")
 await key(KEY_F);await tick(60)
 check(mission.melee.main_hand=="" and mission.melee.off_hand=="","Normal F unequips weapon")
 begin("walk","WALK | NORMAL Z + W INPUT")
 await settle(Vector3(0,0.04,10));await key(KEY_Z);press(KEY_W,true);await tick(150);release();await key(KEY_Z);await tick(20)
 begin("run","RUN | NORMAL W + SHIFT INPUT")
 await settle(Vector3(0,0.04,10));press(KEY_W,true);press(KEY_SHIFT,true);await tick(120);release();await tick(24)
 begin("crouch","CROUCH WALK | NORMAL CTRL + W INPUT")
 await settle(Vector3(0,0.04,10));press(KEY_CTRL,true);press(KEY_W,true);await tick(120);release();await tick(30)
 begin("slide","ORIGINAL FULL SEATED SLIDE | SHIFT + W THEN CTRL")
 await settle(Vector3(0,0.04,10));press(KEY_W,true);press(KEY_SHIFT,true);await tick(44);press(KEY_CTRL,true);await tick(48);press(KEY_CTRL,false);await tick(44);release();await tick(40)
 check(seen("slide","SLIDE") and mission.player.get_state_name()=="GROUND","Original slide enters and fully recovers")
 begin("roll","ORIGINAL FULL ROLL | W + V INPUT")
 await settle(Vector3(0,0.04,10));press(KEY_W,true);await tick(20);await key(KEY_V);await tick(88);release();await tick(40)
 check(seen("roll","ROLL") and mission.player.get_state_name()=="GROUND","Original roll enters and fully recovers")
 begin("climb","ORIGINAL CLIMB | W + SPACE INPUT")
 await settle(Vector3(8.7,0.04,-1.2));press(KEY_W,true);await tick(16);await key(KEY_SPACE,6);await tick(84);release();await tick(50)
 check(seen("climb","MANTLE") and mission.player.get_state_name()=="GROUND","Original climb enters and fully recovers")
 begin("finish","SINGLE SWORD RETAINED | ORIGINAL MOVEMENT RETAINED")
 release()
 await tick(30)
 var dual_seen:=false;var walk_seen:=false;var run_seen:=false;var crouch_seen:=false
 for row in rows:
  dual_seen=dual_seen or row.dual
  walk_seen=walk_seen or (row.segment=="walk" and row.speed>1.0 and row.speed<2.1)
  run_seen=run_seen or (row.segment=="run" and row.speed>5.0)
  crouch_seen=crouch_seen or (row.segment=="crouch" and row.crouched and row.speed>0.1)
 check(not dual_seen,"No dual-wield frame")
 check(walk_seen and run_seen and crouch_seen,"Walk/run/crouch reached real controller motion")
 var report:={"method":"Real field_run scene with normal InputEventKey/MouseButton routing, not human play; no animation seeks, phase writes, injected damage or stat refill","fixtures":["starting teleports","full armor","fixed following review camera"],"fps":60,"delivery_fps":30,"total_frames":frame,"frames":rows,"inputs":inputs,"events":events,"checks":checks,"failed":failed}
 var file:=FileAccess.open(out+"/sword-impact.json",FileAccess.WRITE);file.store_string(JSON.stringify(report));file.close()
 print("SWORD_IMPACT|frames=",frame,"|failed=",failed);quit(0 if failed==0 else 3)
