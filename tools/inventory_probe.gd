extends SceneTree
func _initialize():
 run.call_deferred()
func run():
 var scene=load('res://scenes/field_run.tscn').instantiate()
 root.add_child(scene)
 await process_frame
 var inv=scene.get_node('HUD')._inventory
 for c in inv.cells:
  if c.grid_id==1 and c.cell.y==0: print(c.name,' ',c.position,' ',c.size,' min ',c.get_combined_minimum_size())
 quit()
