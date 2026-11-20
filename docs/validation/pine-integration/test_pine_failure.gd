extends SceneTree
var failures=[]
func _initialize():run.call_deferred()
func ticks(n:=3):
 for i in n:await process_frame
func run():
 var early=load("res://scenes/maps/pine_forest.tscn").instantiate()
 root.add_child(early);current_scene=early
 root.remove_child(early)
 await ticks(8)
 if early.ready_for_play:failures.append("detached scene finished setup")
 early.free();current_scene=null
 var invalid=load("res://scenes/maps/pine_forest.tscn").instantiate()
 invalid.position=Vector3(1000,0,1000);root.add_child(invalid);current_scene=invalid
 for i in 6:await physics_frame;await process_frame
 var layer=invalid.get_node_or_null("MapLoadFailure")
 if invalid.ready_for_play or invalid.placement_errors.is_empty() or layer==null or not paused:failures.append("failure not visible and paused")
 var rejected=invalid.placement_errors.size()
 if layer!=null:
  var button=layer.get_child(0).get_child(1)
  button.pressed.emit()
  await ticks(12)
  if current_scene==invalid or paused or current_scene.scene_file_path!="res://scenes/front_menu.tscn":failures.append("failure return did not recover to menu")
 print("PINE_FAILURE|",JSON.stringify({"failures":failures,"rejected_points":rejected,"failure_layer":layer!=null,"returned_to_menu":current_scene.scene_file_path=="res://scenes/front_menu.tscn"}))
 paused=false;current_scene.queue_free();await ticks(5);quit(1 if failures.size() else 0)
