extends SceneTree
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,title:String):
 checks+=1
 if not ok:failures+=1
 print(("PASS|" if ok else "FAIL|")+title)
func ticks(n:=3):
 for i in n:await process_frame
func wait_scene(expected:String)->bool:
 var deadline=Time.get_ticks_msec()+30000
 while Time.get_ticks_msec()<deadline:
  await create_timer(0.01).timeout
  if is_instance_valid(current_scene) and current_scene.scene_file_path==expected:return true
 return false
func run():
 root.size=Vector2i(1920,1080)
 change_scene_to_file("res://scenes/front_menu.tscn")
 await ticks(8)
 var menu=current_scene
 check(menu.selected==0 and menu.entries[0].scene=="res://scenes/field_run.tscn","Original map is default")
 check(menu.map_buttons[1].disabled and not menu.entries[1].enabled,"Unverified forest is explicitly disabled")
 menu.select_map(1);check(menu.selected==0,"Disabled map cannot be selected programmatically")
 for viewport_size in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(1280,1024)]:
  root.size=viewport_size;await ticks()
  var rect=menu.canvas.get_global_rect()
  check(rect.position.x>=-0.1 and rect.position.y>=-0.1 and rect.end.x<=viewport_size.x+0.1 and rect.end.y<=viewport_size.y+0.1,"Menu fits "+str(viewport_size))
 root.size=Vector2i(1920,1080);await ticks()
 menu._start_path("res://scenes/missing_map.tscn")
 check(not menu.loading and not menu.last_error.is_empty() and not menu.start_button.disabled,"Missing scene recovers without leaving menu")
 menu.start_selected();check(menu.loading and menu.start_button.disabled,"Actual threaded loading starts and guards repeated click")
 menu.start_selected();menu.cancel_loading()
 var settle_deadline=Time.get_ticks_msec()+30000
 while not menu.pending_paths.is_empty() and Time.get_ticks_msec()<settle_deadline:
  await create_timer(0.01).timeout
 check(menu.pending_paths.is_empty(),"Canceled request completes and is consumed without entering")
 check(current_scene==menu and not menu.loading and not menu.start_button.disabled,"Cancel cannot later enter the old request")
 menu.start_selected()
 var entered=await wait_scene("res://scenes/field_run.tscn")
 check(entered,"Retry enters original live mission")
 if not entered:
  print("LOAD_DIAGNOSTIC|",menu.last_error,"|",menu.loading);quit(1);return
 await ticks(15)
 var mission=current_scene
 check(mission.has_node("FieldControls") and mission.has_node("HUD") and mission.has_node("FieldVitals"),"Existing gameplay and instruments preserved")
 var hud=mission.get_node("HUD")
 hud._open_menu("pause");await ticks()
 var found=false
 for b in hud._buttons:
  if b.text=="返回主菜单":found=true
 check(paused and found,"Pause retains controls and exposes return to menu")
 hud._return_to_front_menu("res://scenes/missing_menu.tscn")
 await ticks()
 var error_label=hud._surface.get_node_or_null("MenuReturnError")
 check(paused and error_label!=null and error_label.is_visible_in_tree(),"Failed return shows visible error in paused menu")
 hud._return_to_front_menu()
 check(await wait_scene("res://scenes/front_menu.tscn"),"Pause returns to actual main menu")
 check(not paused and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Return releases pause and captured pointer")
 current_scene.start_selected()
 check(await wait_scene("res://scenes/field_run.tscn"),"Second entry creates another playable mission")
 await ticks(10)
 check(current_scene.cargo==0 and not current_scene.completed,"New mission begins without stale completion state")
 current_scene.get_node("HUD")._return_to_front_menu()
 await wait_scene("res://scenes/front_menu.tscn")
 print("FRONT_MENU_RESULT|checks=%d|failures=%d"%[checks,failures])
 current_scene.queue_free();await ticks();quit(1 if failures else 0)
