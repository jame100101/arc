extends SceneTree
var m
var rows=[]
var frame:=0
var phase=''
func _initialize():run.call_deferred()
func step(n:int):
 for i in n:
  await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png('res://.audit/camera-training-video/%04d.png'%frame)
  frame+=1
  var r=m.player.get_node('CameraRig')
  rows.append({'phase':phase,'dip':r._dip,'dip_v':r._dip_v,'player':str(m.player.position),'cam':str(r._cam.global_position),'obstructed':r.last_obstructed,'yaw':r.yaw})
func run():
 root.size=Vector2i(640,360)
 DirAccess.make_dir_recursive_absolute('res://.audit/camera-training-video')
 m=load('res://scenes/field_run.tscn').instantiate();root.add_child(m);current_scene=m
 phase='settle';await step(12)
 phase='move';Input.action_press('move_forward');await step(8);Input.action_release('move_forward')
 phase='turn';for i in 12:m.player.get_node('CameraRig').add_look(PI/48,0);await step(1)
 phase='jump';Input.action_press('jump');await step(1);Input.action_release('jump');await step(20)
 phase='settle_after_landing';await step(36)
 var failures=[]
 var final=m.player.get_node('CameraRig')
 if absf(final._dip)>.001 or absf(final._dip_v)>.01:failures.append('landing did not settle')
 var f=FileAccess.open('res://.audit/pine-camera-review/training-render.json',FileAccess.WRITE);f.store_string(JSON.stringify({'failures':failures,'rows':rows},'  '));f.close()
 print('CAMERA_TRAINING ',JSON.stringify({'failures':failures,'frames':rows.size(),'final_dip':final._dip,'training_targets':m.melee.training_targets.size()}));quit(1 if failures.size() else 0)
