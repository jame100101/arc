extends SceneTree
## Synthetic native pointer/key events against actual scene, not OS device evidence.
var checks:=0
var failures:=0
var inv:Control
var hud:Node
func _initialize(): run.call_deferred()
func check(ok:bool,title:String):
 checks+=1
 if not ok:failures+=1
 print(("PASS|" if ok else "FAIL|")+title)
func tick(n:=3):
 for i in n:await process_frame
func tab():
 for down in [true,false]:
  var e:=InputEventKey.new();e.keycode=KEY_TAB;e.physical_keycode=KEY_TAB;e.pressed=down
  Input.parse_input_event(e);await tick()
func pointer(pos:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down
 Input.parse_input_event(e);await tick()
func motion(pos:Vector2,relative:Vector2):
 var e:=InputEventMouseMotion.new();e.position=pos;e.global_position=pos;e.relative=relative;e.button_mask=MOUSE_BUTTON_MASK_LEFT
 Input.parse_input_event(e);await tick()
func point(p:Vector2)->Vector2:return inv.canvas.position+p*inv.canvas.scale
func run():
 root.size=Vector2i(1920,1080)
 var field=load("res://scenes/field_run.tscn").instantiate();root.add_child(field);current_scene=field
 await tick(15)
 hud=field.get_node("HUD");inv=hud._inventory
 await tab()
 var start:=point(Vector2(636,809));var target:=point(Vector2(1300,1060))
 var original_grid:int=inv.items[0].grid;var original_cell:Vector2i=inv.items[0].cell
 await pointer(start,true);await motion(start+Vector2(100,100),Vector2(100,100))
 check(root.gui_is_dragging(),"Actual native drag starts")
 await tab()
 check(not inv.visible,"Tab closes inventory during held drag")
 check(not root.gui_is_dragging(),"Closing cancels active inventory drag")
 await tab()
 check(inv.visible and not root.gui_is_dragging(),"Reopening does not revive stale preview")
 await motion(target,target-start);await pointer(target,false)
 check(inv.items[0].grid==original_grid and inv.items[0].cell==original_cell,"Release after reopening cannot commit old drag")
 await pointer(start,true);await motion(start+Vector2(100,100),Vector2(100,100));await motion(target,target-start)
 check(root.gui_is_dragging(),"Fresh drag after reopen still starts")
 await pointer(target,false)
 check(inv.items[0].grid==2 and inv.items[0].cell==Vector2i.ZERO,"Fresh native drop still moves intended item")
 var foreign:=Control.new();root.add_child(foreign)
 foreign.force_drag({"inventory_source":-1},null)
 check(root.gui_is_dragging(),"Independent foreign drag fixture starts")
 await tab();check(not paused,"Closing restores gameplay")
 check(root.gui_is_dragging(),"Hiding inventory does not cancel another control drag")
 root.gui_cancel_drag();foreign.queue_free()
 print("DRAG_CLOSE_RESULT|checks=%d|failures=%d"%[checks,failures])
 field.queue_free();await tick();quit(1 if failures else 0)
