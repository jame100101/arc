extends Control
## Native, asset-free menu. Uses actual threaded scene loading, no timed progress.
const Catalog = preload("res://scripts/menu/map_catalog.gd")
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
const DESIGN := Vector2(1440,900)
var canvas: Control
var map_buttons: Array[Button] = []
const Appearance=preload("res://scripts/player/appearance_catalog.gd")
var character_buttons:Array[Button]=[]
var start_button: Button
var back_button: Button
var quit_button: Button
var title_label: Label
var description_label: Label
var preview: TextureRect
var preview_caption: Label
var selection_summary: Label
var status_label: Label
var progress_bar: ProgressBar
var entries: Array = []
var selected := 0
var loading := false
var requested_path := ""
var last_error := ""
var pending_paths: Dictionary = {}
func _ready() -> void:
 get_tree().paused = false
 Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
 entries = Catalog.maps()
 var bg := ColorRect.new()
 bg.color = Color("141518")
 bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(bg)
 canvas = Control.new();canvas.name="MenuCanvas";canvas.size=DESIGN
 add_child(canvas)
 _text("02  选择角色",Rect2(99,514,480,36),22,Color("b4b5af"))
 character_buttons.append(_button("机械骨骼",Rect2(96,564,238,60),func():select_character(Appearance.ROBOT)))
 character_buttons.append(_button("人类 · 贴身裤",Rect2(350,564,246,60),func():select_character(Appearance.HUMAN)))
 _text("ARC",Rect2(96,72,500,96),76,Color("f2f0e8"))
 _text("01  选择地图",Rect2(99,237,480,44),22,Color("b4b5af"))
 for i in entries.size():
  var row := _button("%02d    %s%s" % [i+1,entries[i].title,"" if entries[i].enabled else " · 未就绪"],Rect2(96,309+i*84,500,66),func(): select_map(i))
  row.name="Map_"+str(entries[i].id)
  row.alignment=HORIZONTAL_ALIGNMENT_LEFT
  row.add_theme_constant_override("outline_size",0)
  row.disabled=not bool(entries[i].enabled)
  row.tooltip_text="场景尚未接入" if row.disabled else ""
  map_buttons.append(row)
 _line(Rect2(666,238,1,383))
 preview=TextureRect.new();preview.position=Vector2(740,238);preview.size=Vector2(600,300)
 preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
 preview.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(preview)
 preview_caption=_text("地图预览 · 场景实拍",Rect2(740,206,600,26),16,Color("b4b5af"))
 title_label=_text("",Rect2(740,552,600,46),34,Color("f2f0e8"))
 description_label=_text("",Rect2(740,606,600,70),20,Color("b4b5af"))
 description_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 _line(Rect2(96,690,1248,1))
 status_label=_text("",Rect2(98,640,540,34),18,Color("b4b5af"))
 progress_bar=ProgressBar.new();progress_bar.position=Vector2(98,674);progress_bar.size=Vector2(1244,3)
 progress_bar.add_theme_font_size_override("font_size",1)
 progress_bar.show_percentage=false;progress_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 progress_bar.add_theme_stylebox_override("background",UI.style(Color("292c29"),Color.TRANSPARENT,0))
 progress_bar.add_theme_stylebox_override("fill",UI.style(Color("aeb9a0"),Color.TRANSPARENT,0))
 canvas.add_child(progress_bar);progress_bar.hide()
 start_button=_button("开始",Rect2(96,742,320,60),start_selected);start_button.name="Start"
 back_button=_button("取消",Rect2(440,742,200,60),cancel_loading);back_button.name="Cancel";back_button.hide()
 quit_button=_button("退出",Rect2(1144,742,200,60),func():get_tree().quit());quit_button.name="Quit"
 selection_summary=_text("",Rect2(440,742,640,32),20,Color("f2f0e8"))
 _text("方向键选择 · Enter 确认 · Tab 切换",Rect2(440,782,640,28),16,Color("b4b5af"))
 get_viewport().size_changed.connect(_resize)
 _wire_focus();_resize();select_map(0);select_character(Appearance.selected_id);start_button.grab_focus()
func _text(text:String,rect:Rect2,font_size:int,color:Color)->Label:
 var label:=Label.new();label.text=text;label.position=rect.position;label.size=rect.size
 var font:Font=UI.FONT.duplicate();font.fallbacks=[load("res://assets/ui/NotoSansSC.otf")]
 label.add_theme_font_override("font",font);label.add_theme_font_size_override("font_size",font_size)
 label.add_theme_color_override("font_color",color);label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 canvas.add_child(label);return label
func _line(rect:Rect2)->void:
 var line:=ColorRect.new();line.position=rect.position;line.size=rect.size;line.color=Color("3a3e38");line.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(line)
func _button(text:String,rect:Rect2,action:Callable)->Button:
 var button:=Button.new();button.text=text;button.position=rect.position;button.size=rect.size
 UI.apply_button(button,Color("20231f"),22)
 var font:Font=UI.FONT.duplicate();font.fallbacks=[load("res://assets/ui/NotoSansSC.otf")]
 button.add_theme_font_override("font",font)
 button.add_theme_stylebox_override("normal",UI.style(Color("20231f"),Color("4c5248"),1))
 button.add_theme_stylebox_override("focus",UI.style(Color.TRANSPARENT,Color("f2f0e8"),3))
 button.add_theme_stylebox_override("disabled",UI.style(Color("191b19"),Color("30342f"),1))
 button.pressed.connect(action);canvas.add_child(button);return button
func _resize()->void:
 var factor:=minf(size.x/DESIGN.x,size.y/DESIGN.y)
 canvas.scale=Vector2.ONE*factor;canvas.position=(size-DESIGN*factor)*0.5
func select_map(index:int)->void:
 if loading or index<0 or index>=entries.size() or not bool(entries[index].enabled):return
 selected=index;title_label.text=str(entries[index].title);description_label.text=str(entries[index].description)
 var image_path="res://assets/ui/maps/"+str(entries[index].id)+".png"
 preview.texture=load(image_path) if ResourceLoader.exists(image_path) else null
 preview_caption.text="地图预览 · 场景实拍 · 测试版" if str(entries[index].id)=="pine_forest" else "地图预览 · 场景实拍"
 for i in map_buttons.size():
  _set_selection_style(map_buttons[i],i==selected)
 status_label.text="";last_error="";_update_selection_summary()
func start_selected()->void:
 if loading or not bool(entries[selected].enabled):return
 _start_path(str(entries[selected].scene))
func _start_path(path:String)->void:
 if loading:return
 last_error="";requested_path=path
 if not ResourceLoader.exists(path,"PackedScene"):
  _fail("无法读取地图，请重试。");return
 if not pending_paths.has(path):
  var error:=ResourceLoader.load_threaded_request(path,"PackedScene")
  if error!=OK:
   _fail("无法加载地图，请重试。");return
  pending_paths[path]=true
 loading=true;selection_summary.hide();start_button.disabled=true;quit_button.disabled=true
 for button in map_buttons:button.disabled=true
 for button in character_buttons:button.disabled=true
 status_label.text="正在加载…";progress_bar.value=0;progress_bar.show();back_button.show();back_button.grab_focus()
func cancel_loading()->void:
 if not loading:return
 # The engine request may finish in cache; this menu no longer consumes it.
 loading=false;requested_path="";_restore_buttons();status_label.text="";start_button.grab_focus()
func _restore_buttons()->void:
 start_button.disabled=false;quit_button.disabled=false;back_button.hide();progress_bar.hide();selection_summary.show()
 for i in map_buttons.size():map_buttons[i].disabled=not bool(entries[i].enabled)
 for button in character_buttons:button.disabled=_appearance_override()
func _fail(message:String)->void:
 loading=false;last_error=message;status_label.text=message;requested_path=""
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
 if not loading:return
 var progress:Array=[]
 var state:=ResourceLoader.load_threaded_get_status(requested_path,progress)
 if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
  if not progress.is_empty():progress_bar.value=clampf(float(progress[0]),0,1)*100.0
 elif state==ResourceLoader.THREAD_LOAD_LOADED:
  var scene:=ResourceLoader.load_threaded_get(requested_path) as PackedScene
  pending_paths.erase(requested_path)
  if scene==null:_fail("地图无法打开，请重试。");return
  loading=false;requested_path="";status_label.text="正在进入…";progress_bar.hide()
  var error:=get_tree().change_scene_to_packed(scene)
  if error!=OK:_fail("地图无法打开，请重试。")
 elif state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
  _fail("加载失败，请重试。")
func _unhandled_input(event:InputEvent)->void:
 # Loading-only local pad fallback. Do not mutate the shared InputMap or gameplay bindings.
 if not loading or event.is_echo():return
 var pad_cancel=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B and event.pressed
 if event.is_action_pressed("ui_cancel") or pad_cancel:
  cancel_loading();get_viewport().set_input_as_handled()

func select_character(id:String)->void:
 if loading or not Appearance.choose(id):return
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
func _appearance_override()->bool:
 return OS.get_environment("ARC_HUMAN_APPEARANCE")=="1" or OS.get_environment("ARC_BOX_ROBOT_APPEARANCE")=="1"

func _wire_focus()->void:
 var order:Array[Button]=[]
 order.append_array(map_buttons);order.append_array(character_buttons);order.append(start_button);order.append(quit_button)
 for i in order.size():
  order[i].focus_next=order[i].get_path_to(order[(i+1)%order.size()])
  order[i].focus_previous=order[i].get_path_to(order[(i-1+order.size())%order.size()])

func _selection_style(active:bool)->StyleBoxFlat:
 var box=UI.style(Color("37432e") if active else Color("20231f"),Color("b4c79b") if active else Color("4c5248"),2 if active else 1)
 box.content_margin_left=18;box.content_margin_right=18
 return box

func _set_selection_style(button:Button,active:bool)->void:
 button.add_theme_stylebox_override("normal",_selection_style(active))
 var hover=_selection_style(active);hover.bg_color=Color("435036") if active else Color("2c302a")
 button.add_theme_stylebox_override("hover",hover)
 var pressed=_selection_style(active);pressed.bg_color=Color("50613b")
 button.add_theme_stylebox_override("pressed",pressed)
