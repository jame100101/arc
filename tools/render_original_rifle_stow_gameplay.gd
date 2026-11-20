extends SceneTree
var mission:Node
func _initialize():run.call_deferred()
func tick(n:int):
 for i in n:await physics_frame;await process_frame
func run():
 Engine.physics_ticks_per_second=60
 root.size=Vector2i(960,640)
 mission=load('res://scenes/field_run.tscn').instantiate();root.add_child(mission);current_scene=mission
 await tick(45)
 var pc=mission.player;var gun=mission.firearm;var rig=pc.get_node('CameraRig')
 pc.teleport(Vector3(0,0.04,12),0.0);rig.yaw=0.0;rig.pitch=-0.12
 await tick(25)
 if not gun.pickup_from(gun.targets[0]) or not gun.equip():push_error('fixture equip failed');quit(2);return
 await tick(45)
 DirAccess.make_dir_recursive_absolute('res://.audit/stow-gameplay-v3-fixed')
 var e:=InputEventKey.new();e.physical_keycode=KEY_F;e.keycode=KEY_F;e.pressed=true;Input.parse_input_event(e)
 var rows=[]
 for i in 105:
  if i==1:e=e.duplicate();e.pressed=false;Input.parse_input_event(e)
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png('res://.audit/stow-gameplay-v3-fixed/f%03d.png'%i)
  rows.append({'frame':i,'time':gun.holster_time,'active':gun.holstering,'equipped':gun.equipped,'back':gun.pose.back_stowed,'visible':gun.pose.weapon.visible})
 var active_frames:=0;var timing_errors:=0
 for i in rows.size():
  if rows[i].active:active_frames+=1
  if i>0 and rows[i].active and rows[i-1].active:
   if absf(float(rows[i].time)-float(rows[i-1].time)-1.0/60.0)>0.0001:timing_errors+=1
 print('GAMEPLAY_TIMING active_frames=',active_frames,' errors=',timing_errors)
 if active_frames<75 or active_frames>79 or timing_errors>0:push_error('Run capture with --fixed-fps 60; wrong sample timing');quit(3);return
 var f=FileAccess.open('res://.audit/stow-gameplay-v3-fixed/state.json',FileAccess.WRITE);f.store_string(JSON.stringify(rows))
 print('GAMEPLAY_END equipped=',gun.equipped,' back=',gun.pose.back_stowed,' visible=',gun.pose.weapon.visible)
 quit(0 if not gun.equipped and gun.pose.back_stowed and gun.pose.weapon.visible else 1)
