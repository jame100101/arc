extends SceneTree
# Actual field scene; synthetic controls and mission interaction adapter.
# Chapter teleport/setup is excluded from capture and recorded separately.
var m
var pc
var rig
var label:Label
var chapter:=''
var rows=[]
var events=[]
var frame:=0
var tick_count:=0
var recording:=false
var held_interact:=false
var render:=false
var states={}
func _initialize():run.call_deferred()
func action(a:String,on:bool):
 if on:Input.action_press(a)
 else:Input.action_release(a)
func ticks(n:int):
 for i in n:
  await physics_frame;await process_frame
  if not paused:m.advance_mission(1.0/60.0,held_interact)
  if recording:
   states[pc.STATE_NAMES[pc.state]]=true
   if pc.traverse_kind>0:states['traverse_'+str(pc.traverse_kind)]=true
   if tick_count%3==0:
    rows.append({'frame':frame,'chapter':chapter,'state':pc.state,'traverse':pc.traverse_kind,'position':str(pc.position),'cargo':m.cargo,'armor':m.armor.equipped,'ammo':m.firearm.ammo,'shots':m.firearm.shots_fired,'melee_phase':m.melee.phase,'attacks':m.melee.attack_id,'hits':m.melee.hit_count,'back_stowed':m.firearm.pose.back_stowed,'equipped':m.firearm.equipped})
    if render:
     await RenderingServer.frame_post_draw
     root.get_texture().get_image().save_png('res://.audit/robot-systems/f%04d.png'%frame)
    frame+=1
   tick_count+=1
func start(name:String):
 chapter=name;label.text=name+'\nACTUAL FIELD SCENE | SYNTHETIC INPUT | SOFTWARE RENDER'
 states={};recording=true;tick_count=0
func stop():
 events.append({'chapter':chapter,'states':states.duplicate(),'end_position':str(pc.position),'cargo':m.cargo,'armor':m.armor.equipped,'shots':m.firearm.shots_fired,'ammo':m.firearm.ammo,'attacks':m.melee.attack_id,'hits':m.melee.hit_count,'back_stowed':m.firearm.pose.back_stowed,'equipped':m.firearm.equipped})
 recording=false;print('CHAPTER ',JSON.stringify(events[-1]))
func place(p:Vector3,yaw:=0.0):
 for a in ['move_forward','sprint','crouch','jump','roll','aim','melee_attack']:action(a,false)
 held_interact=false
 pc.teleport(p,yaw);rig.yaw=yaw;rig.pitch=-0.14
 await ticks(20)
func run():
 render=DisplayServer.get_name()!='headless';Engine.physics_ticks_per_second=60;root.size=Vector2i(960,640)
 m=load('res://scenes/field_run.tscn').instantiate();root.add_child(m);current_scene=m
 await physics_frame;await process_frame
 pc=m.player;rig=pc.get_node('CameraRig');m.set_physics_process(false)
 var layer:=CanvasLayer.new();root.add_child(layer);label=Label.new();layer.add_child(label);label.position=Vector2(24,100);label.add_theme_font_size_override('font_size',18)
 DirAccess.make_dir_recursive_absolute('res://.audit/robot-systems')
 await ticks(45)
 await place(Vector3(0,.04,12));start('01 / WALK - SPRINT - SLIDE')
 action('move_forward',true);await ticks(35);action('sprint',true);await ticks(55);action('crouch',true);await ticks(70);action('crouch',false);action('move_forward',false);action('sprint',false);await ticks(20);stop()
 await place(Vector3(0,.04,10));start('02 / JUMP - LAND - ROLL')
 action('jump',true);await ticks(30);action('jump',false);await ticks(45);action('move_forward',true);action('roll',true);await ticks(3);action('roll',false);await ticks(50);action('move_forward',false);await ticks(22);stop()
 await place(Vector3(-4.7,.04,1.6));start('03 / LOW WALL VAULT')
 action('move_forward',true);await ticks(14);action('jump',true);await ticks(65);action('jump',false);action('move_forward',false);await ticks(41);stop()
 await place(Vector3(8,.04,-1.8));start('04 / PLATFORM MANTLE')
 action('move_forward',true);await ticks(15);action('jump',true);await ticks(85);action('jump',false);action('move_forward',false);await ticks(20);stop()
 await place(Vector3(-5.3,.04,5.2));start('05 / SUPPLY CASE INTERACTION')
 held_interact=true;await ticks(90);held_interact=false;await ticks(30);stop()
 await place(Vector3(2.7,.04,10.0));start('06 / PICK UP AND EQUIP ARMOR')
 held_interact=true;await ticks(90);held_interact=false;await ticks(30);stop()
 # Drop chest armor after its dedicated demonstration to reveal mechanical action.
 m.armor.drop_equipped('chest')
 await place(Vector3(1,.04,13.8),PI);start('07 / RIFLE PICKUP - EQUIP')
 held_interact=true;await ticks(90);held_interact=false;events.append({'rifle_equip_result':m.firearm.equip()});await ticks(90);stop()
 await place(Vector3(3.2,.04,12.0),PI);start('08 / AIM - FIRE - RELOAD')
 action('aim',true);await ticks(30)
 for i in 4:
  events.append({'fire_result':m.firearm.request_fire()});await ticks(14)
 events.append({'reload_result':m.firearm.request_reload()});await ticks(190);action('aim',false);await ticks(24);stop()
 start('09 / ORIGINAL BACK STOW');events.append({'stow_result':m.firearm.unequip()});await ticks(105);stop()
 await place(Vector3(-2,.04,14.65),PI);start('10 / SWORD PICKUP - EQUIP')
 held_interact=true;await ticks(115);held_interact=false;events.append({'sword_equip_result':m.melee.equip_weapon('sword')});await ticks(65);stop()
 await place(Vector3(3.2,.04,13.6),PI);start('11 / SWORD CUTS - GUARD')
 events.append({'attack_result':m.melee.request_attack()});await ticks(70)
 events.append({'attack_result':m.melee.request_attack()});await ticks(70)
 action('aim',true);await ticks(40);action('aim',false);await ticks(15);stop()
 for item in [['axe',-5.1],['spear',-8.2],['shield',-11.3]]:
  await place(Vector3(item[1],.04,14.65),PI);start('12 / '+str(item[0]).to_upper()+' PICKUP - EQUIP - ACTION')
  held_interact=true;await ticks(115);held_interact=false
  events.append({'equip':item[0],'result':m.melee.equip_weapon(item[0])});await ticks(35)
  if item[0]=='shield':
   action('aim',true);await ticks(65);action('aim',false)
  else:
   events.append({'attack_result':m.melee.request_attack()});await ticks(65)
  stop()
 await place(Vector3(-2.8,.04,8.5));start('13 / PHYSICAL CRATE PUSH')
 m.melee.stow_weapon('main');m.melee.stow_weapon('off');action('move_forward',true);await ticks(120);action('move_forward',false);await ticks(30);events.append({'crate_position':str(m._push_crate.position)});stop()
 for slot in m.armor.EXTRA_SPAWNS:
  var pos:Vector3=m.armor.EXTRA_SPAWNS[slot]
  await place(pos+Vector3(0,.04,1.0));start('14 / ARMOR SLOT - '+str(slot).to_upper())
  held_interact=true;await ticks(90);held_interact=false;await ticks(15);events.append({'armor_slot':slot,'equipped':m.armor.equipment[slot].equipped});stop()
 await place(Vector3(0,.04,10));start('15 / EQUIPMENT INVENTORY')
 m.get_node('HUD')._open_menu('inventory');await ticks(90);m.get_node('HUD')._open_menu('');stop()
 await place(Vector3(7,1.54,-4.7));start('14 / SECOND SUPPLY CASE')
 held_interact=true;await ticks(90);held_interact=false;await ticks(15);stop()
 await place(Vector3(-5.5,.04,-9.6));start('15 / RECOVER POWER CELL')
 held_interact=true;await ticks(90);held_interact=false;await ticks(15);events.append({'battery':m.battery});stop()
 await place(Vector3(4.5,.04,-14.3));start('16 / INSTALL CELL - OPEN GATE')
 held_interact=true;await ticks(90);held_interact=false;await ticks(100);events.append({'powered':m.powered,'gate_y':m._door_y});stop()
 await place(Vector3(0,.04,-23.5));start('17 / EXTRACTION TIMER')
 await ticks(250);events.append({'mission_completed':m.completed});stop()
 start('18 / PAUSE MENU')
 m.get_node('HUD')._open_menu('pause');await ticks(60);m.get_node('HUD')._open_menu('');stop()
 var out={'boundary':'software-render actual field_run; synthetic action presses and public gameplay calls; teleports only between chapters; not human acceptance','missing':['No flight/glider/flyer system exists in current controller'],'events':events,'frames':rows,'fps':20}
 FileAccess.open('res://.audit/robot-systems/state.json',FileAccess.WRITE).store_string(JSON.stringify(out))
 print('SYSTEMS_END frames=',frame);quit()
