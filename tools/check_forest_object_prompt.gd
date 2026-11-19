extends SceneTree
var m
var p
var h
var rows:Array=[]
var errors:Array=[]
func _initialize(): run.call_deferred()
func tick(n:int=1):
 for i in n:
  # physics continues via the real main loop.
  await process_frame
func snap(tag:String):
 RenderingServer.force_draw()
 var img:=root.get_texture().get_image()
 var instruments=h._instruments
 var pos:Vector3=p.global_position
 var cam:Vector3=instruments._map_camera.global_position
 var data:Dictionary=h._state
 var values:Dictionary=instruments.bar_values(data)
 var stats:Dictionary=m.get_player_stats()
 var mapimg:Image=instruments._map_viewport.get_texture().get_image()
 var sh: String = mapimg.get_data().hex_encode().sha256_text()
 var projected: Vector2 = root.get_camera_3d().unproject_position(data.target_world+Vector3.UP*0.75)
 rows.append({'tag':tag,'size':str(img.get_size()),'p':str(pos),'map_cam':str(cam),'shared_world':instruments._map_viewport.world_3d==m.get_world_3d(),'map_hash':sh,'map_size':str(mapimg.get_size()),'energy':stats.energy,'ratio':values.energy_ratio,'energy_label':values.energy_text,'health':stats.health,'id':data.interaction_id,'ready':data.interaction_ready,'progress':data.interaction_progress,'phase':h._interaction_phase,'cargo':m.cargo,'toast':h._toast,'projected':str(projected)})
 if tag!='02_narrow' and img.get_size()!=Vector2i(1280,720): errors.append(tag+' not native 720p')
 if Vector2(pos.x-cam.x,pos.z-cam.z).length()>.20 or instruments._map_viewport.world_3d!=m.get_world_3d(): errors.append(tag+' map not tracking')
 if absf(float(values.energy_ratio)-float(stats.energy)/float(stats.max_energy))>0.008: errors.append(tag+' stale energy')
 img.save_png('user://object-prompt/'+tag+'.png')
func release():
 for a in ['move_left','move_right','move_forward','move_back','sprint']: Input.action_release(a)
func walk(goal:Vector3,sprint:bool=false):
 for i in 240:
  var d:Vector3=goal-p.position;d.y=0
  if d.length()<.34:
   release();await tick(2);return
  release()
  d=d.normalized().rotated(Vector3.UP,-p.get_camera_yaw())
  if absf(d.x)>.03:Input.action_press('move_right' if d.x>0 else 'move_left',absf(d.x))
  if absf(d.z)>.03:Input.action_press('move_back' if d.z>0 else 'move_forward',absf(d.z))
  if sprint:Input.action_press('sprint')
  await tick()
 release();errors.append('route stalled')
func run():
 DirAccess.make_dir_recursive_absolute("user://object-prompt")
 root.size=Vector2i(1280,720)
 RenderingServer.render_loop_enabled=false
 m=load('res://scenes/maps/pine_forest.tscn').instantiate();root.add_child(m);current_scene=m;p=m.player;h=m.get_node('HUD')
 for i in 30:
  if m.ready_for_play:break
  await tick()
 await tick(12)
 print("ABOUT_TO_CAPTURE ",root.size)
 await snap('00_spawn')
 await walk(Vector3(17.7,0,34),true)
 await snap('01_approach')
 if m._nearest_target().get('id','')!='supply_a': errors.append('wrong target')
 Input.action_press('interact')
 for i in 140:
  if float(m.get_ui_state().interaction_progress)>=0.35 or m.cargo>0:break
  await tick()
 await snap('02_hold')
 if float(m.get_ui_state().interaction_progress)<=0.0: errors.append('no hold observed')
 root.size=Vector2i(640,480);await tick(2);await snap('02_narrow')
 root.size=Vector2i(1280,720);Input.action_release('interact');await tick(3);await snap('02_cancel')
 if float(m.get_ui_state().interaction_progress)!=0 or m.cargo!=0:errors.append('cancel failed')
 Input.action_press('interact')
 for i in 140:
  if m.cargo==1:break
  await tick()
 Input.action_release('interact')
 await tick(3)
 await snap('03_pickup')
 if m.cargo!=1:errors.append('pickup failed')
 await tick(100)
 await snap('04_recovery')
 if float(rows[1].energy)>=float(rows[0].energy):errors.append('no stamina drain')
 if float(rows[-1].energy)<=float(rows[1].energy):errors.append('no stamina recovery')
 if rows[0].map_hash==rows[1].map_hash:errors.append('minimap pixel image identical after route')
 var f:=FileAccess.open('user://object-prompt/result.json',FileAccess.WRITE)
 f.store_string(JSON.stringify({'rows':rows,'errors':errors,'method':'Godot original forest and controller, action-injected, llvmpipe, no teleport/overlay'},'  '));f.close()
 print('FOREST_HUD ',JSON.stringify({'errors':errors,'energy':[rows[0].energy,rows[1].energy,rows[-1].energy]}))
 quit(1 if errors.size() else 0)
