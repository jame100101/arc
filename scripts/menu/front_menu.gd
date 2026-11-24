extends Control
## Frameless menu. Glass tint is reserved for controls, not decorative panel frames or top strips.
const Catalog = preload("res://scripts/menu/map_catalog.gd")
const Missions = preload("res://scripts/campaign/mission_catalog.gd")
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
const DESIGN := Vector2(1440,900)
const PROFILE_UNREADABLE := "无法读取玩家档案。可以重试，或进入训练场。"
const CHARACTER_SAVE_FAILED := "角色选择未保存，请重试。"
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
var preview: TextureRect
var backdrop: TextureRect
var preview_placeholder: Label
var preview_caption: Label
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
 backdrop=TextureRect.new();backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
 backdrop.texture=preload("res://assets/ui/maps/training.png")
 backdrop.modulate=Color(0.50,0.61,0.67,0.41)
 add_child(backdrop)
 var tint:=ColorRect.new()
 tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 tint.color=Color("#0c182048");tint.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(tint)
 canvas = Control.new();canvas.name="MenuCanvas";canvas.size=DESIGN
 add_child(canvas)
 _text("02  选择角色",Rect2(99,514,480,36),22,Color("b4b5af"))
 character_buttons.append(_button("机械骨骼",Rect2(96,564,238,60),func():select_character(Appearance.ROBOT)))
 character_buttons.append(_button("人类 · 贴身裤",Rect2(350,564,246,60),func():select_character(Appearance.HUMAN)))
 _text("ARC",Rect2(96,72,500,96),76,Color("f2f0e8"))
 _text("01  选择地图",Rect2(99,237,480,44),22,Color("b4b5af"))
 for i in mini(entries.size(), 3):
  var row_rect := Rect2(96,309+i*84,500,66) if i < 2 else Rect2(96,467,500 if entries.size() == 3 else 386,41)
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
  mission_previous = _button("‹",Rect2(490,467,49,41),func():_cycle_mission(-1))
  mission_previous.name = "MissionPrevious"
  mission_previous.tooltip_text = "上一项已解锁行动"
  mission_next = _button("›",Rect2(547,467,49,41),func():_cycle_mission(1))
  mission_next.name = "MissionNext"
  mission_next.tooltip_text = "下一项已解锁行动"
 preview_placeholder=_text("暂无预览图",Rect2(740,238,600,300),20,Color("c4dce1"))
 preview_placeholder.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 preview_placeholder.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 preview=TextureRect.new();preview.position=Vector2(740,238);preview.size=Vector2(600,300)
 preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 preview.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(preview)
 preview_caption=_text("地图预览 · 场景实拍",Rect2(740,206,600,26),16,Color("b4b5af"))
 title_label=_text("",Rect2(740,552,600,46),34,Color("f2f0e8"))
 description_label=_text("",Rect2(740,606,600,70),20,Color("b4b5af"))
 description_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 status_label=_text("",Rect2(98,640,540,34),18,Color("b4b5af"))
 progress_bar=ProgressBar.new();progress_bar.position=Vector2(98,674);progress_bar.size=Vector2(1244,3)
 progress_bar.add_theme_font_size_override("font_size",1)
 progress_bar.show_percentage=false;progress_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 progress_bar.add_theme_stylebox_override("background",UI.style(Color("292c29"),Color.TRANSPARENT,0))
 progress_bar.add_theme_stylebox_override("fill",UI.style(Color("aeb9a0"),Color.TRANSPARENT,0))
 canvas.add_child(progress_bar);progress_bar.hide()
 ridge_loadout_button = _button("",Rect2(96,689,360,42),_toggle_ridge_loadout)
 ridge_loadout_button.name = "RidgeLoadoutChoice"
 ridge_loadout_button.hide()
 start_button=_button("开始",Rect2(96,742,320,60),start_selected);start_button.name="Start"
 _bound_button_text(start_button,Vector2(320,60))
 back_button=_button("取消",Rect2(440,742,200,60),cancel_loading);back_button.name="Cancel";back_button.hide()
 quit_button=_button("退出",Rect2(1144,742,200,60),func():get_tree().quit());quit_button.name="Quit"
 selection_summary=_text("",Rect2(440,742,640,32),20,Color("f2f0e8"))
 _text("方向键选择 · Enter 确认 · Tab 切换",Rect2(440,782,640,28),16,Color("b4b5af"))
 get_viewport().size_changed.connect(_resize)
 _wire_focus();_resize();select_map(0);_refresh_character_selection();start_button.grab_focus()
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
 return "%02d    %s%s" % [index + 1, entries[index].title, "" if entries[index].enabled else " · 未就绪"]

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
 selected=index;title_label.text=str(entries[index].title);description_label.text=str(entries[index].description)
 if index >= 2:
  visible_mission_index = index
  var row := map_buttons[2]
  row.text = _map_label(index)
  row.tooltip_text = str(entries[index].title)
 var image_path="res://assets/ui/maps/"+str(entries[index].get("preview_id", entries[index].id))+".png"
 preview.texture=load(image_path) if ResourceLoader.exists(image_path,"Texture2D") else null
 if preview.texture!=null:
  backdrop.texture=preview.texture
 else:
  backdrop.texture=null
 preview_placeholder.visible=preview.texture==null
 preview_caption.text="地图预览 · 场景实拍" if preview.texture else "地图预览"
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
 ridge_loadout_button.text = "装备准备：携带晨星脉冲器" if carry else "装备准备：基础"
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
 loading=true;selection_summary.hide();start_button.disabled=true;quit_button.disabled=true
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
 start_button.disabled=false;quit_button.disabled=false;back_button.hide();progress_bar.hide();selection_summary.show()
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
 start_button.text="进入"+str(entries[selected].title).replace(" · 测试版","")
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
 order.append(start_button);order.append(quit_button)
 for i in order.size():
  order[i].focus_next=order[i].get_path_to(order[(i+1)%order.size()])
  order[i].focus_previous=order[i].get_path_to(order[(i-1+order.size())%order.size()])

func _selection_style(active:bool)->StyleBoxFlat:
 var box=UI.style(Color("#2e5b55d9") if active else Color("#283d49bc"),Color("b5e2d9") if active else Color("#91bdcb88"),2 if active else 1,6)
 box.content_margin_left=18;box.content_margin_right=18
 return box

func _set_selection_style(button:Button,active:bool)->void:
 button.add_theme_stylebox_override("normal",_selection_style(active))
 var hover=_selection_style(active);hover.bg_color=Color("#3d6e67e8") if active else Color("#3d5966d9")
 button.add_theme_stylebox_override("hover",hover)
 var pressed=_selection_style(active);pressed.bg_color=Color("#41776ce8")
 button.add_theme_stylebox_override("pressed",pressed)
