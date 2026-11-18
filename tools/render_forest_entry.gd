extends SceneTree
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(960,640)
 var m=load('res://scenes/maps/pine_forest.tscn').instantiate();root.add_child(m);current_scene=m
 for i in 12:await physics_frame;await process_frame
 print('FOREST_ENTRY ',m.ready_for_play,' ',m.placement_errors)
 if not m.ready_for_play:quit(1);return
 DirAccess.make_dir_recursive_absolute('res://.audit/pine-current')
 var rig=m.player.get_node('CameraRig')
 for i in 3:
  rig.yaw=float(i)*1.1
  for j in 3:await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png('res://.audit/pine-current/entry-%d.png'%i)
 print('FOREST_COUNTS trees=',m.stage.tree_batches[0].transforms.size()+m.stage.tree_batches[1].transforms.size(),' groundcover=',m.stage.get_node('OriginalGroundcover').total_instances,' colliders=',m.stage.collision_tree_count)
 quit()
