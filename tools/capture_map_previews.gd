extends SceneTree
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(960,480)
 for item in [['training','res://scenes/field_run.tscn'],['pine_forest','res://scenes/maps/pine_forest.tscn']]:
  var m=load(item[1]).instantiate();root.add_child(m);current_scene=m
  for i in 12:await physics_frame;await process_frame
  m.get_node('HUD').hide()
  for i in 2:await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png('res://assets/ui/maps/'+item[0]+'.png')
  print('MAP_PREVIEW ',item[0]);m.queue_free();await process_frame;await process_frame
 quit()
