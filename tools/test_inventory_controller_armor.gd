extends SceneTree
var fail=[]
var passed=0
func _initialize():call_deferred("run")
func ck(value,label):
 print("PASS " if value else "FAIL ",label)
 if value:passed+=1
 else:fail.append(label)
func pad(button):
 for pressed in [true,false]:
  var e=InputEventJoypadButton.new();e.button_index=button;e.pressed=pressed;Input.parse_input_event(e)
  for i in 3:await process_frame
func key(code):
 for pressed in [true,false]:
  var e=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;Input.parse_input_event(e)
  for i in 3:await process_frame
func run():
 var scene=load("res://scenes/field_run.tscn").instantiate()
 root.add_child(scene);current_scene=scene
 for i in 60:await physics_frame
 var hud=scene.find_child("FieldHUD",true,false)
 if not hud:
  for node in scene.get_children():
   if node.get_script()!=null and node.get_script().resource_path.ends_with("/field_hud.gd"):hud=node
 var inv=hud._inventory
 var armor=scene.armor
 for slot in ["helmet","boots"]:
  var item=armor._create_pickup("audit_"+slot,scene.player.position,70,false,slot)
  ck(armor.equip_from(item),"seed actual armor "+slot)
 for i in 5:await process_frame
 ck(scene.player.is_on_floor(),"actual player grounded")
 ck(armor.selected_slot=="boots","boots selected after equip")
 await pad(JOY_BUTTON_BACK)
 ck(inv.visible,"Back opens actual inventory")
 ck(root.gui_get_focus_owner()==inv.armor_slots["boots"],"focus selected boots")
 # Discover shortest actual Control neighbor route, then replay D-pad only.
 var dirs=[SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]
 var buttons=[JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]
 var queue=[[root.gui_get_focus_owner(),[]]]
 var seen={}
 var route=[]
 while not queue.is_empty():
  var pair=queue.pop_front();var node=pair[0]
  if node==inv.armor_slots["helmet"]:route=pair[1];break
  if seen.has(node):continue
  seen[node]=true
  for j in 4:
   var nxt=node.find_valid_focus_neighbor(dirs[j])
   if nxt!=null:queue.append([nxt,pair[1]+[buttons[j]]])
 print("DPAD_ROUTE ",route)
 for button in route:await pad(button)
 ck(root.gui_get_focus_owner()==inv.armor_slots["helmet"],"D-pad reaches helmet")
 await pad(JOY_BUTTON_A)
 ck(armor.selected_slot=="helmet","A routes to actual armor helmet selection")
 await pad(JOY_BUTTON_BACK);await pad(JOY_BUTTON_BACK)
 ck(root.gui_get_focus_owner()==inv.armor_slots["helmet"],"Back reopen retains helmet focus")
 # Find route to actual drop control through D-pad.
 queue=[[root.gui_get_focus_owner(),[]]];seen={};route=[]
 while not queue.is_empty():
  var pair=queue.pop_front();var node=pair[0]
  if node==inv.armor_drop:route=pair[1];break
  if seen.has(node):continue
  seen[node]=true
  for j in 4:
   var nxt=node.find_valid_focus_neighbor(dirs[j])
   if nxt!=null:queue.append([nxt,pair[1]+[buttons[j]]])
 print("DROP_ROUTE ",route)
 for button in route:await pad(button)
 ck(root.gui_get_focus_owner()==inv.armor_drop,"D-pad reaches drop action")
 await pad(JOY_BUTTON_A)
 ck(not armor.equipment.helmet.equipped and armor.equipment.boots.equipped,"actual drop removes helmet preserves boots")
 ck(not inv.visible,"drop closes inventory")
 await key(KEY_TAB)
 ck(inv.visible,"keyboard Tab still opens")
 inv.armor_slots["boots"].pressed.emit()
 ck(armor.selected_slot=="boots","boots button signal selects actual slot")
 await key(KEY_TAB)
 await key(KEY_G)
 ck(not armor.equipment.boots.equipped,"G still drops selected boots")
 await key(KEY_TAB)
 inv.select_armor_slot("helmet")
 for i in 3:await process_frame
 var pos=inv.armor_slots["boots"].get_global_rect().get_center()
 for pressed in [true,false]:
  var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;e.position=pos;e.global_position=pos;Input.parse_input_event(e)
  for i in 3:await process_frame
 ck(armor.selected_slot=="boots","actual mouse click selects boots")
 ck(hud._blocked_armor_detail().contains("Tab") and not hud._blocked_armor_detail().contains("G "),"keyboard mouse blocked hint uses Tab not G")
 await pad(JOY_BUTTON_DPAD_UP)
 ck(hud._blocked_armor_detail().contains("Back"),"pad blocked hint uses Back")
 await pad(JOY_BUTTON_B)
 ck(not inv.visible,"B closes actual inventory")
 scene.queue_free()
 for i in 6:await process_frame
 print("RESULT ",JSON.stringify({"passed":passed,"failures":fail}))
 quit(0 if fail.is_empty() else 1)
