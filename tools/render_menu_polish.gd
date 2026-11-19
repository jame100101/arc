extends SceneTree
func _initialize():run.call_deferred()
func run():
 for before in [true,false]:
  for sz in [Vector2i(1280,800),Vector2i(1280,720),Vector2i(1920,1080)]:
   root.size=sz
   var m=load('res://scenes/front_menu.tscn').instantiate()
   if before:m.set_script(load('res://docs/evidence/ui-polish/before-menu.gd'))
   root.add_child(m);current_scene=m;await process_frame
   m.select_character('human');m.select_map(1)
   for i in 3:await process_frame
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png('res://.audit/ui-polish/%s-%dx%d.png'%['before' if before else 'after',sz.x,sz.y])
   m.queue_free();await process_frame;await process_frame
 print('MENU_POLISH_VIEWS_DONE');quit()
