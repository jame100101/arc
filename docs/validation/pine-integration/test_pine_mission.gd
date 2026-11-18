extends SceneTree
func _initialize():run.call_deferred()
func run():
 var scene=load("res://scenes/maps/pine_forest.tscn").instantiate()
 root.add_child(scene);current_scene=scene
 for i in 15:await physics_frame
 print("PINE_READY|",scene.ready_for_play,"|",scene.placement_errors)
 print("PINE_SPAWN|",scene.player.global_position,"|EXIT|",scene.EXIT_CENTER)
 print("PINE_TARGETS|",scene._targets.map(func(t):return [t.id,t.point]))
 print("PINE_SYSTEMS|",is_instance_valid(scene.armor),"|",is_instance_valid(scene.melee),"|",is_instance_valid(scene.firearm))
 print("PINE_MAP|",scene.get_node("HUD")._instruments.map_ready)
 scene.queue_free();for i in 5:await process_frame
 quit()
