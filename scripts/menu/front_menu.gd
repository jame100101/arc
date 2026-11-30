extends Control
## Frameless menu. Glass tint is reserved for controls, not decorative panel frames or top strips.
const Catalog = preload("res://scripts/menu/map_catalog.gd")
const Missions = preload("res://scripts/campaign/mission_catalog.gd")
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
const DESIGN := Vector2(1440,900)
const PROFILE_UNREADABLE := "档案读取失败 · 可重试或训练"
const CHARACTER_SAVE_FAILED := "角色未保存，请重试"
var canvas: Control
var map_buttons: Array[Button] = []
var mission_previous: Button
var mission_next: Button
var visible_mission_index := 2
const Appearance=preload("res://scripts/player/appearance_catalog.gd")
var character_buttons:Array[Button]=[]
var start_button: Button
var back_button: Button
var quit_button: Button
var ridge_loadout_button: Button
var ridge_loadout_choice := Missions.RIDGE_LOADOUT_BASIC
var requested_ridge_loadout := Missions.RIDGE_LOADOUT_BASIC
var title_label: Label
var description_label: Label
var backdrop: TextureRect
var fading_backdrop: TextureRect
var operation_line: Label
var _backdrop_tween: Tween
var selection_summary: Label
var status_label: Label
var progress_bar: ProgressBar
var entries: Array = []
var selected := 0
var loading := false
var requested_path := ""
var requested_mission := ""
var last_error := ""
var pending_paths: Dictionary = {}
var _profile_open_failed := false
var _profile_reload_pending := false
func _ready() -> void:
 get_tree().paused = false
 Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
 ArcCampaign.disarm_launch()
 _profile_open_failed = ArcCampaign.open_profile() != OK
 if not _profile_open_failed:
  Appearance.choose(str(ArcCampaign.snapshot().get("character_id", Appearance.HUMAN)))
 entries = _available_entries(ArcCampaign.snapshot().get("unlocked_missions", []) if not _profile_open_failed else [])
 if _profile_open_failed:
  for entry in entries:
   if not str(entry.get("mission_id", "")).is_empty(): entry["enabled"] = false
 var bg := ColorRect.new()
 bg.color = Color("101a20")
 var spectrum := Shader.new()
 spectrum.code = """shader_type canvas_item;
void fragment() {
 vec2 p = UV;
 float sky = pow(1.0 - p.y, 1.7);
 vec2 d = (p - vec2(0.70, 0.29)) * vec2(1.05, 1.35);
 float halo = exp(-dot(d,d) * 6.0);
 vec3 base = mix(vec3(.035,.058,.080),vec3(.095,.165,.198),sky);
 COLOR = vec4(base + vec3(.041,.102,.116) * halo,1.0);
}"""
 var background_material := ShaderMaterial.new()
 background_material.shader = spectrum
 bg.material = background_material
 bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(bg)
 backdrop=_scene_backdrop()
 fading_backdrop=_scene_backdrop()
 fading_backdrop.hide()
 var grade:=ColorRect.new()
 grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 grade.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var grade_material:=ShaderMaterial.new()
 grade_material.shader=preload("res://scripts/menu/front_menu_grade.gdshader")
 grade.material=grade_material
 add_child(grade)
 canvas = Control.new();canvas.name="MenuCanvas";canvas.size=DESIGN
 add_child(canvas)
 _text("ARC",Rect2(92,71,420,102),76,Color("edf1e8"))
 _text("行动",Rect2(92,214,410,30),19,Color("b7c7c5"))
 _text("角色",Rect2(92,468,410,30),19,Color("b7c7c5"))
 character_buttons.append(_button("机械骨骼",Rect2(92,514,199,46),func():select_character(Appearance.ROBOT)))
 character_buttons.append(_button("人类",Rect2(303,514,199,46),func():select_character(Appearance.HUMAN)))
 for i in mini(entries.size(), 3):
  var row_rect := Rect2(92,252+i*56,410,46) if i < 2 else Rect2(92,364,410 if entries.size() == 3 else 304,46)
  var row := _button(_map_label(i),row_rect,func(): _press_map_row(i))
  row.name="Map_campaign" if i == 2 and entries.size() > 3 else "Map_"+str(entries[i].id)
  if i == 2 and entries.size() > 3:
   _bound_button_text(row,row_rect.size)
  row.alignment=HORIZONTAL_ALIGNMENT_LEFT
  row.add_theme_constant_override("outline_size",0)
  row.disabled=not bool(entries[i].enabled)
  row.tooltip_text=(PROFILE_UNREADABLE if _profile_open_failed else "场景尚未接入") if row.disabled else ""
  map_buttons.append(row)
 if entries.size() > 3:
  mission_previous = _button("‹",Rect2(406,364,43,46),func():_cycle_mission(-1))
  mission_previous.name = "MissionPrevious"
  mission_previous.tooltip_text = "上一项已解锁行动"
  mission_next = _button("›",Rect2(459,364,43,46),func():_cycle_mission(1))
  mission_next.name = "MissionNext"
  mission_next.tooltip_text = "下一项已解锁行动"
 operation_line=_text("",Rect2(588,548,740,31),18,Color("a9d9cc"))
 title_label=_text("",Rect2(588,581,740,84),55,Color("f2f3ea"))
 description_label=_text("",Rect2(588,674,708,57),21,Color("c4d0cd"))
 description_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 status_label=_text("",Rect2(92,584,410,38),17,Color("b7c7c5"))
 progress_bar=ProgressBar.new();progress_bar.position=Vector2(588,815);progress_bar.size=Vector2(290,3)
 progress_bar.add_theme_font_size_override("font_size",1)
 progress_bar.show_percentage=false;progress_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 progress_bar.add_theme_stylebox_override("background",UI.style(Color("292c29"),Color.TRANSPARENT,0))
 progress_bar.add_theme_stylebox_override("fill",UI.style(Color("aeb9a0"),Color.TRANSPARENT,0))
 canvas.add_child(progress_bar);progress_bar.hide()
 ridge_loadout_button = _button("",Rect2(92,645,410,43),_toggle_ridge_loadout)
 ridge_loadout_button.name = "RidgeLoadoutChoice"
 ridge_loadout_button.hide()
 start_button=_button("开始",Rect2(588,755,290,54),start_selected);start_button.name="Start"
 _style_primary(start_button)
 back_button=_button("取消",Rect2(892,755,148,54),cancel_loading);back_button.name="Cancel";back_button.hide()
 quit_button=_button("退出",Rect2(92,755,116,54),func():get_tree().quit());quit_button.name="Quit"
 if OS.has_feature("arc_web_preview"):
  quit_button.hide()
 selection_summary=_text("",Rect2(92,827,410,30),20,Color("f2f0e8"))
 selection_summary.hide()
 get_viewport().size_changed.connect(_resize)
 _wire_focus();_resize();select_map(0);_refresh_character_selection();start_button.grab_focus()
func _scene_backdrop()->TextureRect:
 var scene:=TextureRect.new()
 scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 scene.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 scene.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 scene.mouse_filter=Control.MOUSE_FILTER_IGNORE
 scene.modulate=Color(0.89,0.96,0.96,1.0)
 add_child(scene)
 return scene

func _set_backdrop(texture:Texture2D)->void:
 if backdrop.texture==texture:return
 if _backdrop_tween != null:_backdrop_tween.kill()
 if backdrop.texture != null and DisplayServer.get_name() != "headless":
  fading_backdrop.texture=backdrop.texture
  fading_backdrop.modulate.a=1.0
  fading_backdrop.show()
  _backdrop_tween=create_tween()
  _backdrop_tween.tween_property(fading_backdrop,"modulate:a",0.0,0.18)
  _backdrop_tween.tween_callback(func():
   fading_backdrop.hide()
   fading_backdrop.texture=null)
 backdrop.texture=texture

func _operation_caption(entry:Dictionary)->String:
 var mission_id:=str(entry.get("mission_id",""))
 var chapter:=Missions.MAIN_MISSION_IDS.find(mission_id)
 if mission_id==Missions.RIDGE_SIDE_ID:return "支线  /  山脊中继站"
 if chapter<0:return ""
 var label:="主线  %02d / %02d" % [chapter+1,Missions.MAIN_MISSION_IDS.size()]
 var area:=str(entry.title).get_slice(" · ",0)
 return label+"   /   "+area if title_label.text!=area else label

func _text(text:String,rect:Rect2,font_size:int,color:Color)->Label:
 var label:=Label.new();label.text=text;label.position=rect.position;label.size=rect.size
 var font:Font=UI.FONT.duplicate();font.fallbacks=[load("res://assets/ui/NotoSansSC.otf")]
 label.add_theme_font_override("font",font);label.add_theme_font_size_override("font_size",font_size)
 label.add_theme_color_override("font_color",color);label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 canvas.add_child(label);return label
func _button(text:String,rect:Rect2,action:Callable)->Button:
 var button:=Button.new();button.text=text;button.position=rect.position;button.size=rect.size
 UI.apply_button(button,Color("20231f"),22)
 var font:Font=UI.FONT.duplicate();font.fallbacks=[load("res://assets/ui/NotoSansSC.otf")]
 button.add_theme_font_override("font",font)
 _set_selection_style(button,false)
 button.add_theme_stylebox_override("focus",UI.style(Color("#a9e4df24"),Color("b8f0e2"),2,6))
 button.add_theme_stylebox_override("disabled",UI.style(Color("#16242d92"),Color("#7d9ba147"),1,6))
 _bound_button_text(button,rect.size)
 button.pressed.connect(action);canvas.add_child(button);return button
func _bound_button_text(button:Button,declared_size:Vector2)->void:
 # A long translation must not become Button's minimum width or grow its hit area.
 button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 button.clip_text=true
 button.size=declared_size
func _resize()->void:
 var factor:=minf(size.x/DESIGN.x,size.y/DESIGN.y)
 canvas.scale=Vector2.ONE*factor;canvas.position=(size-DESIGN*factor)*0.5
func _available_entries(unlocked: Array) -> Array:
 return Catalog.maps(unlocked)

func _map_label(index: int) -> String:
 return str(entries[index].get("menu_title", entries[index].title))

func _press_map_row(index: int) -> void:
 select_map(visible_mission_index if index == 2 else index)

func _cycle_mission(direction: int) -> void:
 if loading or entries.size() <= 3:
  return
 var candidate := visible_mission_index
 for _step in range(entries.size() - 2):
  candidate = 2 + posmod(candidate - 2 + direction, entries.size() - 2)
  if bool(entries[candidate].enabled):
   select_map(candidate)
   return

func select_map(index:int)->void:
 if loading or index<0 or index>=entries.size() or not bool(entries[index].enabled):return
 if selected != index:ridge_loadout_choice = Missions.RIDGE_LOADOUT_BASIC
 selected=index
 title_label.text=str(entries[index].get("menu_title", entries[index].title)).trim_suffix(" · 支线")
 description_label.text=str(entries[index].description)
 description_label.visible=not description_label.text.is_empty()
 if index >= 2:
  visible_mission_index = index
  var row := map_buttons[2]
  row.text = _map_label(index)
  row.tooltip_text = str(entries[index].title)
 var entry:Dictionary=entries[index]
 operation_line.text=_operation_caption(entry)
 var image_path="res://assets/ui/maps/"+str(entry.get("preview_id",entry.id))+".png"
 var jpeg_path:=image_path.trim_suffix(".png")+".jpg"
 if ResourceLoader.exists(jpeg_path,"Texture2D"):image_path=jpeg_path
 var scene:Texture2D=load(image_path) as Texture2D if ResourceLoader.exists(image_path,"Texture2D") else null
 _set_backdrop(scene)
 for i in map_buttons.size():
  _set_selection_style(map_buttons[i],(i if i < 2 else visible_mission_index)==selected)
 status_label.text=_idle_status();last_error="";_update_selection_summary();_refresh_ridge_loadout()
func _idle_status()->String:
 return PROFILE_UNREADABLE if _profile_open_failed else ArcCampaign.menu_summary()
func _refresh_ridge_loadout() -> void:
 var available := str(entries[selected].get("mission_id","")) == Missions.RIDGE_SIDE_ID and ArcCampaign.can_choose_ridge_pulse()
 if not available:ridge_loadout_choice = Missions.RIDGE_LOADOUT_BASIC
 ridge_loadout_button.visible = available and not loading
 var carry := ridge_loadout_choice == Missions.RIDGE_DURABLE_PULSE
 ridge_loadout_button.text = "携带 · 晨星脉冲器" if carry else "装备 · 基础"
 ridge_loadout_button.tooltip_text = "切换基础装备或携带已回收的晨星脉冲器"
 _set_selection_style(ridge_loadout_button,carry)
 _wire_focus()

func _toggle_ridge_loadout() -> void:
 if not ridge_loadout_button.visible or loading:return
 ridge_loadout_choice = (Missions.RIDGE_LOADOUT_BASIC if ridge_loadout_choice == Missions.RIDGE_DURABLE_PULSE
  else Missions.RIDGE_DURABLE_PULSE)
 _refresh_ridge_loadout()

func start_selected()->void:
 if loading or not bool(entries[selected].enabled):return
 _start_path(str(entries[selected].scene), str(entries[selected].get("mission_id", "")), ridge_loadout_choice)
func _start_path(path:String,mission_id:String="",loadout:=Missions.RIDGE_LOADOUT_BASIC)->void:
 if loading or _profile_reload_pending:return
 if _profile_open_failed and not mission_id.is_empty():
  status_label.text=PROFILE_UNREADABLE
  return
 last_error="";requested_path=path;requested_mission=mission_id;requested_ridge_loadout=loadout
 if not ResourceLoader.exists(path,"PackedScene"):
  _fail("无法读取地图，请重试。");return
 if not pending_paths.has(path):
  var error:=ResourceLoader.load_threaded_request(path,"PackedScene")
  if error!=OK:
   _fail("无法加载地图，请重试。");return
  pending_paths[path]=true
 loading=true;start_button.disabled=true;quit_button.disabled=true
 _refresh_ridge_loadout()
 for button in map_buttons:button.disabled=true
 if mission_previous != null:
  mission_previous.disabled = true
  mission_next.disabled = true
 for button in character_buttons:button.disabled=true
 status_label.text="正在加载…";progress_bar.value=0;progress_bar.show();back_button.show();back_button.grab_focus()
func cancel_loading()->void:
 if not loading:return
 # The engine request may finish in cache; this menu no longer consumes it.
 loading=false;requested_path="";requested_mission="";_clear_ridge_loadout()
 _restore_buttons();status_label.text=_idle_status();_update_selection_summary();start_button.grab_focus()
func _clear_ridge_loadout()->void:
 ridge_loadout_choice=Missions.RIDGE_LOADOUT_BASIC
 requested_ridge_loadout=Missions.RIDGE_LOADOUT_BASIC
 ArcCampaign.disarm_launch()
 _refresh_ridge_loadout()
func _restore_buttons()->void:
 start_button.disabled=false;quit_button.disabled=false;back_button.hide();progress_bar.hide()
 for i in map_buttons.size():map_buttons[i].disabled=not bool(entries[i if i < 2 else visible_mission_index].enabled)
 if mission_previous != null:
  mission_previous.disabled = false
  mission_next.disabled = false
 if _profile_open_failed:
  _refresh_character_selection()
 else:
  for button in character_buttons:button.disabled=_appearance_override()
func _fail(message:String)->void:
 loading=false;last_error=message;status_label.text=message;requested_path="";requested_mission=""
 _clear_ridge_loadout()
 _restore_buttons();start_button.text="重试";start_button.grab_focus()
func _process(_delta:float)->void:
 for path in pending_paths.keys():
  if loading and path==requested_path:continue
  var idle_state:=ResourceLoader.load_threaded_get_status(path)
  if idle_state==ResourceLoader.THREAD_LOAD_LOADED:
   ResourceLoader.load_threaded_get(path)
   pending_paths.erase(path)
  elif idle_state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
   pending_paths.erase(path)
 if _profile_reload_pending and pending_paths.is_empty():
  _profile_reload_pending = false
  if get_tree().reload_current_scene() != OK:
   status_label.text="已读到档案，但未能刷新菜单。请重试。"
  return
 if not loading:return
 var progress:Array=[]
 var state:=ResourceLoader.load_threaded_get_status(requested_path,progress)
 if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
  if not progress.is_empty():progress_bar.value=clampf(float(progress[0]),0,1)*100.0
 elif state==ResourceLoader.THREAD_LOAD_LOADED:
  var scene:=ResourceLoader.load_threaded_get(requested_path) as PackedScene
  pending_paths.erase(requested_path)
  if scene==null:_fail("地图无法打开，请重试。");return
  var mission_id:=requested_mission
  var ridge_choice:=requested_ridge_loadout
  loading=false;requested_path="";requested_mission="";requested_ridge_loadout=Missions.RIDGE_LOADOUT_BASIC
  status_label.text="正在进入…";progress_bar.hide()
  ArcCampaign.arm_launch(scene.resource_path, mission_id, ridge_choice)
  var error:=get_tree().change_scene_to_packed(scene)
  if error!=OK:
   ArcCampaign.disarm_launch()
   _fail("地图无法打开，请重试。")
 elif state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
  _fail("加载失败，请重试。")
func _unhandled_input(event:InputEvent)->void:
 # Menu-local pad fallback. Do not mutate the shared InputMap or gameplay bindings.
 if event.is_echo():return
 if loading:
  var pad_cancel=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B and event.pressed
  if event.is_action_pressed("ui_cancel") or pad_cancel:
   cancel_loading();get_viewport().set_input_as_handled()
  return
 if not (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A and event.pressed):return
 if event.is_action("ui_accept"):return
 var button:=get_viewport().gui_get_focus_owner() as Button
 if button==null or not canvas.is_ancestor_of(button) or not button.is_visible_in_tree() or button.disabled:return
 get_viewport().set_input_as_handled()
 button.pressed.emit()

func select_character(id:String)->void:
 if loading:return
 if _profile_open_failed:
  if id == Appearance.ROBOT: _retry_open_profile()
  return
 var error: Error = ArcCampaign.choose_character(id)
 if error!=OK:
  status_label.text=CHARACTER_SAVE_FAILED
  return
 if Appearance.choose(id):
  if status_label.text==CHARACTER_SAVE_FAILED: status_label.text=_idle_status()
  _refresh_character_selection()

func _retry_open_profile()->void:
 # This is a read/recovery retry, never a character choice. Rebuild from
 # the reopened durable profile so every real unlocked mission is available.
 if _profile_reload_pending:return
 if ArcCampaign.open_profile() != OK:
  status_label.text=PROFILE_UNREADABLE
  return
 # The existing menu owns canceled background loads until it drains them.
 # Let its normal polling finish before replacing the menu scene.
 _profile_reload_pending = true
 status_label.text="已读取档案，正在刷新菜单…"

func _refresh_character_selection()->void:
 if _profile_open_failed:
  character_buttons[0].text = "重试读取档案"
  character_buttons[0].tooltip_text = "重新读取已保存的战役进度"
  character_buttons[0].disabled = false
  character_buttons[1].disabled = true
  _update_selection_summary()
  return
 for i in character_buttons.size():
  var active=(Appearance.active_id()==Appearance.ROBOT if i==0 else Appearance.active_id()==Appearance.HUMAN)
  character_buttons[i].disabled=_appearance_override()
  character_buttons[i].tooltip_text="调试外观覆盖已启用" if _appearance_override() else ""
  _set_selection_style(character_buttons[i],active)

 _update_selection_summary()
func _update_selection_summary()->void:
 if selection_summary==null:return
 var who="人类" if Appearance.active_id()==Appearance.HUMAN else "机械骨骼"
 selection_summary.text=str(entries[selected].title)+"  /  "+who
 start_button.text="开始训练" if selected == 0 else "出击"
 start_button.tooltip_text="进入"+str(entries[selected].title)
func _appearance_override()->bool:
 return OS.get_environment("ARC_HUMAN_APPEARANCE")=="1" or OS.get_environment("ARC_BOX_ROBOT_APPEARANCE")=="1"

func _wire_focus()->void:
 var order:Array[Button]=[]
 order.append_array(map_buttons)
 if mission_previous != null:
  order.append(mission_previous)
  order.append(mission_next)
  var row:=map_buttons[2]
  row.focus_neighbor_right=row.get_path_to(mission_previous)
  mission_previous.focus_neighbor_left=mission_previous.get_path_to(row)
  mission_previous.focus_neighbor_right=mission_previous.get_path_to(mission_next)
  mission_next.focus_neighbor_left=mission_next.get_path_to(mission_previous)
 order.append_array(character_buttons)
 if is_instance_valid(ridge_loadout_button) and ridge_loadout_button.visible:
  order.append(ridge_loadout_button)
 order.append(start_button)
 if quit_button.visible:order.append(quit_button)
 for i in order.size():
  order[i].focus_next=order[i].get_path_to(order[(i+1)%order.size()])
  order[i].focus_previous=order[i].get_path_to(order[(i-1+order.size())%order.size()])

func _selection_style(active:bool)->StyleBoxFlat:
 var box=UI.style(Color("#467e7399") if active else Color("#253f4978"),Color("#b5e3d6ad") if active else Color("#8ab2bc50"),1,4)
 box.content_margin_left=18;box.content_margin_right=18
 return box

func _set_selection_style(button:Button,active:bool)->void:
 button.add_theme_stylebox_override("normal",_selection_style(active))
 var hover=_selection_style(active);hover.bg_color=Color("#457a70da") if active else Color("#375d6cba")
 button.add_theme_stylebox_override("hover",hover)
 var pressed=_selection_style(active);pressed.bg_color=Color("#41776ce8")
 button.add_theme_stylebox_override("pressed",pressed)

func _style_primary(button:Button)->void:
 button.add_theme_stylebox_override("normal",UI.style(Color("#94cbbce6"),Color("#c3eddf"),1,4))
 button.add_theme_stylebox_override("hover",UI.style(Color("#b1ddca"),Color("#e1fff0"),1,4))
 button.add_theme_stylebox_override("pressed",UI.style(Color("#77b3a3"),Color("#e1fff0"),1,4))
 for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
  button.add_theme_color_override(state,Color("122d2b"))
