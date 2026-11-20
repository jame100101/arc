extends SceneTree
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(1280,800)
 var m=load('res://scenes/front_menu.tscn').instantiate();root.add_child(m);current_scene=m
 await process_frame;m.select_character('human')
 for i in 3:await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png('res://.audit/human-outfit/menu.png')
 print('HUMAN_MENU_RENDER');quit()
