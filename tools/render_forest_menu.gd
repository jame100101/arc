extends SceneTree
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(960,600)
 var m=load('res://scenes/front_menu.tscn').instantiate();root.add_child(m);current_scene=m
 await process_frame;m.select_map(1)
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png('res://.audit/pine-current/menu.png')
 print('PINE_MENU_RENDER ',m.title_label.text,' enabled=',not m.map_buttons[1].disabled)
 quit()
