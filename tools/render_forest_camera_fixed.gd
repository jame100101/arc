extends SceneTree
# Actual original controller and E input. No route teleport. Software render only.
var m
var p
var frame:=0
var evidence=[]
var failures=[]
var label:Label
var telemetry=[]
func _initialize():run.call_deferred()
func step(n:=1):
 for i in n:
  await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png('res://.audit/pine-camera-fixed-video/%04d.png'%frame)
  var rig=p.get_node('CameraRig')
  telemetry.append({'frame':frame,'dip':rig._dip,'dip_v':rig._dip_v,'cam_y':rig._cam.global_position.y,'player_y':p.position.y,'dist':rig._cur_dist,'obstructed':rig.last_obstructed})
  frame+=1
func release():
 for a in ['move_left','move_right','move_forward','move_back']:Input.action_release(a)
func walk(goal:Vector3,title:String):
 label.text=title+' | Software render / scripted input'
 for i in 180:
  if Vector2(p.position.x-goal.x,p.position.z-goal.z).length()<.3:
   release();await step(2);evidence.append({'walk':title,'position':str(p.position)});return
  release()
  var d=(goal-p.position);d.y=0;d=d.normalized().rotated(Vector3.UP,-p.get_camera_yaw())
  if absf(d.x)>.03:Input.action_press('move_right' if d.x>0 else 'move_left',absf(d.x))
  if absf(d.z)>.03:Input.action_press('move_back' if d.z>0 else 'move_forward',absf(d.z))
  await step()
 release();failures.append('route stalled '+title)
func interact(id:String):
 var t=m._nearest_target()
 if t.get('id','')!=id:failures.append('target '+id+' got '+str(t));return
 Input.action_press('interact');await step(18);Input.action_release('interact');await step(2)
 evidence.append({'interact':id,'cargo':m.cargo,'battery':m.battery,'powered':m.powered})
func run():
 root.size=Vector2i(640,360)
 DirAccess.make_dir_recursive_absolute('res://.audit/pine-camera-fixed-video')
 m=load('res://scenes/maps/pine_forest.tscn').instantiate();root.add_child(m);current_scene=m;p=m.player
 for i in 8:await process_frame
 if not m.ready_for_play:quit(1);return
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 var layer=CanvasLayer.new();layer.layer=100;root.add_child(layer)
 label=Label.new();label.position=Vector2(10,338);label.add_theme_font_size_override('font_size',13);layer.add_child(label)
 await walk(Vector3(17.7,0,34),'FOREST / SUPPLY A');await interact('supply_a')
 label.text='TURN RIGHT | Software render / scripted input'
 for i in 18:p.get_node('CameraRig').add_look(PI/72.0,0);await step()
 await walk(Vector3(17.2,0,31),'BATTERY');await interact('battery')
 label.text='TURN LEFT | Software render / scripted input'
 for i in 18:p.get_node('CameraRig').add_look(-PI/72.0,0);await step()
 await walk(Vector3(17.8,0,27.7),'SUPPLY B');await interact('supply_b')
 await walk(Vector3(21.4,0,19.5),'POWER CONSOLE');await interact('console')
 await walk(m.EXIT_CENTER,'EXTRACTION');await step(54)
 if not m.completed:failures.append('extraction incomplete')
 var f=FileAccess.open('res://.audit/pine-camera-fixed-video/result.json',FileAccess.WRITE)
 f.store_string(JSON.stringify({'telemetry':telemetry,'frames':frame,'fps':12,'evidence':evidence,'failures':failures,'completed':m.completed,'method':'actual scene, original controller, synthetic input, software rendering, no route teleports'},'  '));f.close()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 print('FOREST_VIDEO ',JSON.stringify({'frames':frame,'failures':failures}))
 quit(1 if failures.size() else 0)
