extends Control
## Editable, interactive reference reconstruction. All geometry and text are native UI.
## Item illustrations alone use AtlasTexture regions from the supplied reference.
signal close_requested

const DESIGN := Vector2(2560, 1440)
const CELL := 60
const INK := Color("100f14")
const PAPER := Color("f4f4f4")
const MUTED := Color("bebebf")
const LINE := Color("252527")
const ACCENT := Color("547971")
var regular: Font = preload("res://assets/ui/wenrexa/Play-Regular.ttf")
var bold: Font = preload("res://assets/ui/wenrexa/Play-Bold.ttf")
var chinese: Font = preload("res://assets/ui/NotoSansSC.otf")
var atlas: Texture2D = preload("res://assets/ui/wenrexa/reference-atlas.jpg")
var canvas: Control
var item_layer: Control
var overlay_layer: Control
var grids: Array[Dictionary] = []
var items: Array[Dictionary] = []
var cells: Array[Button] = []
var selected := -1
var details_open := true
var selected_info: Label
var status_line: Label
var details_panel: Control
var details_scroll: ScrollContainer
var close_button: Button
var field_state: Dictionary = {}
var art_nodes: Array[Control] = []
var selection_mark: Panel
var _last_field_text := ""
var _field_signature := ""
var field_pack_label: Label

class GridCell extends Button:
	var host: Control
	var grid_id: int
	var cell := Vector2i.ZERO
	func _get_drag_data(_at: Vector2) -> Variant:
		var id: int = host.item_at(grid_id, cell)
		if id < 0: return null
		host.select_item(id)
		var item: Dictionary = host.items[id]
		if item.has("field_id"):
			var field_preview: Control = host.field_item_art(item,Rect2(Vector2.ZERO,Vector2(60,60)))
			field_preview.modulate.a = 0.82
			set_drag_preview(field_preview)
			return {"inventory_item": id}
		var preview := TextureRect.new()
		preview.texture = host.region(item.region)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.custom_minimum_size = Vector2(item.span) * 45.0
		preview.modulate.a = 0.82
		set_drag_preview(preview)
		return {"inventory_item": id}
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("inventory_item") and host.can_place(int(data.inventory_item), grid_id, cell)
	func _drop_data(_at: Vector2, data: Variant) -> void:
		host.move_item(int(data.inventory_item), grid_id, cell)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	regular.fallbacks = [chinese]
	bold.fallbacks = [chinese]
	canvas = Control.new()
	canvas.name = "ReferenceCanvas"
	canvas.size = DESIGN
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	_build_backdrop()
	_build_details()
	_build_inventory()
	_build_backpacks()
	item_layer = Control.new()
	item_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(item_layer)
	overlay_layer = Control.new()
	overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(overlay_layer)
	selection_mark = Panel.new()
	selection_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_mark.add_theme_stylebox_override("panel", style(Color(0.2, 0.4, 0.34, 0.10), Color("94bcb0"), 2))
	overlay_layer.add_child(selection_mark)
	selection_mark.hide()
	selected_info = label("", Rect2(2072, 1000, 393, 234), 19, MUTED, false, overlay_layer)
	selected_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_line = label("", Rect2(202, 1360, 2264, 34), 17, Color("858a88"), false, overlay_layer)
	close_button = button("×", Rect2(2420, 134, 44, 42), func(): close_requested.emit(), canvas, 30)
	close_button.tooltip_text = "返回行动 / Tab / Esc"
	_seed_items()
	_refresh_art()
	_update_scale()
	get_viewport().size_changed.connect(_update_scale)
	set_field_state({})
	visibility_changed.connect(func():
		if not visible: selected_info.text = ""; selection_mark.hide(); selected = -1)

func _update_scale() -> void:
	var viewport := get_viewport_rect().size
	var factor := minf(viewport.x / DESIGN.x, viewport.y / DESIGN.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (viewport - DESIGN * factor) * 0.5

func style(fill: Color, border: Color, width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	return s

func panel(rect: Rect2, fill := Color("17161a"), border := Color("414143"), width := 1, parent: Control = null) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style(fill, border, width))
	(parent if parent != null else canvas).add_child(p)
	return p

func label(text: String, rect: Rect2, font_size := 16, color := PAPER, heavy := false, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", bold if heavy else regular)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	(parent if parent != null else canvas).add_child(l)
	return l

func button(text: String, rect: Rect2, action: Callable, parent: Control = null, font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_override("font", regular)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_hover_color", PAPER)
	b.add_theme_stylebox_override("normal", style(Color("29292b"), Color("69696b")))
	b.add_theme_stylebox_override("hover", style(Color("282426"), Color("676568")))
	b.add_theme_stylebox_override("pressed", style(Color("50613b"), Color("84966d")))
	b.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, Color("91b6a9"), 2))
	b.pressed.connect(action)
	(parent if parent != null else canvas).add_child(b)
	return b

func header(text: String, rect: Rect2) -> void:
	panel(rect)
	panel(Rect2(rect.position, Vector2(rect.size.x, 3)), ACCENT, ACCENT, 0)
	label(text, Rect2(rect.position + Vector2(18, 12), rect.size - Vector2(36, 16)), 30)

func region(rect: Rect2) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = atlas
	t.region = rect
	return t

func sprite(rect: Rect2, source: Rect2, parent: Control = null) -> TextureRect:
	var t := TextureRect.new()
	t.position = rect.position
	t.size = rect.size
	t.texture = region(source)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else canvas).add_child(t)
	return t

func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.size = DESIGN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){vec2 p=UV;vec3 c=vec3(.022,.023,.027);c+=vec3(.17,.071,.073)*exp(-dot((p-vec2(.32,.19))*vec2(2.6,2.0),(p-vec2(.32,.19))*vec2(2.6,2.0))*2.2);c+=vec3(.068,.030,.112)*exp(-dot((p-vec2(.80,.95))*vec2(2.1,2.2),(p-vec2(.80,.95))*vec2(2.1,2.2))*2.0);COLOR=vec4(c,1.0);}"
	var material_bg := ShaderMaterial.new()
	material_bg.shader = shader
	bg.material = material_bg
	canvas.add_child(bg)

func _build_details() -> void:
	header("DETAILS · 示例", Rect2(202, 193, 372, 65))
	details_panel = panel(Rect2(202, 261, 372, 920))
	var groups := [
		["STATUS", 276, [["Maximum Life", "447.650"], ["Current Life", "152.410"], ["Maximum Mana", "1.200.140"], ["Current Mana", "1.000.000"], ["Life Steal", "1.12%"], ["Life per Second", "0.00%"], ["Total Life Bonus", "+78.99%"]]],
		["STATUS ARMOR", 459, [["Armor", "7.455"], ["Block Amount", "0.00%"], ["Cold Resistance", "400"], ["Fire Resistance", "98.77%"], ["Life Steal", "1.12%"], ["Life per Second", "0.00%"], ["Total Life Bonus", "+78.99%"], ["Winter Resistance", "1200"], ["Fire Resistance", "42.77%"], ["Life Steal", "1.12%"], ["Life per Second", "1.00%"], ["Total Life Damage", "+208.99%"]]],
		["MAGIC STATS", 740, [["Winter Resistance", "1200"], ["Fire Resistance", "24.77%"], ["Life Steal", "10.12%"], ["Life per Second", "12.00%"], ["Total Life Damage", "+248.99%"], ["Fire Resistance", "18.77%"], ["Life Steal", "10.12%"], ["Life per Second", "45.00%"], ["Total Life Bonus", "+28.99%"], ["Armor", "70.455"], ["Block Amount", "10.00%"], ["Cold Resistance", "2700"]]]
	]
	var scroll := ScrollContainer.new()
	details_scroll = scroll
	scroll.position = Vector2(17, 14)
	scroll.size = Vector2(319, 832)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.tooltip_text = "鼠标滚轮查看属性 / Scroll to inspect"
	details_panel.add_child(scroll)
	var content := Control.new()
	content.custom_minimum_size = Vector2(319, 924)
	scroll.add_child(content)
	for g in groups:
		var top := float(g[1]) - 275.0
		label(g[0], Rect2(0, top, 306, 22), 16, PAPER, true, content)
		for i in g[2].size():
			var row: Array = g[2][i]
			label(row[0], Rect2(0, top + 26 + i * 19.5, 225, 21), 16, PAPER, false, content)
			var value := label(row[1], Rect2(203, top + 26 + i * 19.5, 99, 21), 16, PAPER, true, content)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 17
	bar.add_theme_stylebox_override("scroll", style(Color("17161b"), Color("414143")))
	bar.add_theme_stylebox_override("grabber", style(Color("606060"), Color("797979")))
	bar.add_theme_stylebox_override("grabber_highlight", style(Color("7b8480"), Color("a4b5ad")))
	bar.add_theme_stylebox_override("grabber_pressed", style(Color("8a9a92"), ACCENT))
	var empty := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for slot in ["increment", "decrement", "increment_highlight", "decrement_highlight", "increment_pressed", "decrement_pressed"]:
		bar.add_theme_icon_override(slot, empty)
	# The supplied reference has a short decorative position marker. Keep that
	# reference appearance separate from the real wheel-scrollable content.
	panel(Rect2(337,14,17,832), Color("17161b"), Color("414143"), 1, details_panel)
	panel(Rect2(337,694,17,68), Color("606060"), Color("797979"), 1, details_panel)

func _build_inventory() -> void:
	header("INVENTORY · 示例", Rect2(590, 193, 634, 65))
	panel(Rect2(590, 261, 634, 920), Color("19161b"))
	panel(Rect2(606, 276, 212, 489), INK, Color("293333"), 2)
	var level := label("Level 70", Rect2(622, 286, 180, 31), 20)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var attrs := [["Strength:", "+710"], ["Dexterity:", "+200"], ["Intelligence:", "+147"], ["Vitality:", "+3500"]]
	for i in attrs.size():
		label(attrs[i][0], Rect2(622, 330 + i * 24, 130, 27), 18, MUTED)
		var value := label(attrs[i][1], Rect2(744, 330 + i * 24, 58, 27), 18, PAPER, true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var props := label("Properties", Rect2(622, 462, 180, 29), 20)
	props.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Damage:", Rect2(622, 508, 111, 24), 16, MUTED)
	var damage := label("+680.412", Rect2(722, 508, 80, 24), 16, Color("38ec40"))
	damage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("Speed Attack", Rect2(622, 532, 180, 24), 16, MUTED)
	label("+180.78/sec.", Rect2(622, 556, 180, 24), 16, PAPER, true)
	button("ABILITIES", Rect2(618, 670, 188, 39), _show_abilities).add_theme_stylebox_override("normal", style(Color("414143"), Color("79797b")))
	button("DETAILS", Rect2(618, 714, 188, 39), _toggle_details)
	var silhouette := Control.new()
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	silhouette.draw.connect(func():
		var points := PackedVector2Array([Vector2(1001, 326),Vector2(1040,326),Vector2(1051,350),Vector2(1092,365),Vector2(1111,421),Vector2(1121,500),Vector2(1133,557),Vector2(1107,566),Vector2(1097,518),Vector2(1067,453),Vector2(1062,544),Vector2(1085,679),Vector2(1074,741),Vector2(1083,760),Vector2(1073,770),Vector2(1030,769),Vector2(1020,662),Vector2(1010,769),Vector2(968,769),Vector2(957,759),Vector2(967,740),Vector2(956,676),Vector2(977,541),Vector2(971,452),Vector2(943,517),Vector2(933,564),Vector2(910,561),Vector2(920,502),Vector2(930,420),Vector2(947,367),Vector2(989,350)])
		for iteration in 2:
			var rounded := PackedVector2Array()
			for i in points.size():
				var next := points[(i+1) % points.size()]
				rounded.append(points[i].lerp(next,0.25))
				rounded.append(points[i].lerp(next,0.75))
			points = rounded
		silhouette.draw_colored_polygon(points, Color("020403")))
	canvas.add_child(silhouette)
	var slots := [["Helmet", Rect2(980,275,81,81), true], ["Shoulder L",Rect2(897,333,63,66),false], ["Shoulder R",Rect2(1080,333,63,66),false], ["Chest",Rect2(969,362,102,136),true], ["Glove L",Rect2(851,426,81,105),false], ["Glove R",Rect2(1108,426,81,105),false], ["Belt",Rect2(973,505,95,40),false], ["Trousers",Rect2(980,552,81,103),false], ["Boots",Rect2(980,662,81,103),false], ["Ruby ring",Rect2(867,547,50,51),true], ["Aqua ring",Rect2(1124,549,50,51),true], ["Flame sword",Rect2(851,612,81,153),true], ["Steel sword",Rect2(1108,612,81,153),true]]
	for entry in slots:
		var rect: Rect2 = entry[1]
		var name_text: String = entry[0]
		var b := button("", rect, func(): _equipment_info(name_text))
		b.name = "Equipment_" + name_text.replace(" ", "_")
		b.tooltip_text = name_text + " · 装备展示槽"
		b.add_theme_stylebox_override("normal", style(INK, Color("293333"), 2))
		if entry[2]: sprite(Rect2(Vector2.ZERO, rect.size), rect, b)
	_add_grid("Inventory", Vector2(606,779), Vector2i(10,6))
	_currency(Rect2(606,1145,602,30), true)

func _build_backpacks() -> void:
	var packs := [["Backpack 6x4",Rect2(1256,193,393,65),Rect2(1256,261,393,666),Vector2(1273,280),Vector2i(6,10),Rect2(1272,891,361,30)], ["Backpack 6x4",Rect2(1256,943,393,66),Rect2(1256,1012,393,304),Vector2(1273,1031),Vector2i(6,4),Rect2(1272,1280,361,30)], ["Backpack 10x6",Rect2(1665,193,634,65),Rect2(1665,261,634,425),Vector2(1682,280),Vector2i(10,6),Rect2(1681,650,602,30)], ["Backpack 6x6",Rect2(1665,700,393,66),Rect2(1665,769,393,425),Vector2(1682,788),Vector2i(6,6),Rect2(1681,1158,361,30)], ["Backpack 6x2",Rect2(2072,700,393,66),Rect2(2072,769,393,186),Vector2(2088,788),Vector2i(6,2),Rect2(2087,919,361,30)]]
	for index in packs.size():
		var pack: Array = packs[index]
		header("FIELD / 任务背包" if index == 0 else pack[0], pack[1])
		panel(pack[2])
		_add_grid(pack[0], pack[3], pack[4])
		if index == 0:
			field_pack_label = label("实际拾取 0 件 · 可拖放",pack[5],18,Color("94bcb0"))
		else: _currency(pack[5])

func _add_grid(title: String, origin: Vector2, dim: Vector2i) -> void:
	var gid := grids.size()
	grids.append({"name": title, "origin": origin, "dim": dim})
	panel(Rect2(origin, Vector2(dim) * CELL), INK, LINE, 2)
	for y in dim.y:
		for x in dim.x:
			var cell := GridCell.new()
			cell.host = self
			cell.grid_id = gid
			cell.cell = Vector2i(x,y)
			cell.name = "Cell_%d_%d_%d" % [gid,x,y]
			cell.position = origin + Vector2(x,y) * CELL
			cell.size = Vector2(CELL,CELL)
			var grid_style := style(INK, LINE, 0)
			grid_style.border_width_left = 2
			grid_style.border_width_top = 2
			grid_style.border_width_right = 2 if x == dim.x - 1 else 0
			grid_style.border_width_bottom = 2 if y == dim.y - 1 else 0
			cell.add_theme_stylebox_override("normal", grid_style)
			cell.add_theme_stylebox_override("hover", style(Color("242d2a"), Color("678a7c"), 2))
			cell.add_theme_stylebox_override("pressed", style(Color("304138"), Color("a3bcae"), 2))
			cell.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, Color("94bcb0"), 2))
			cell.pressed.connect(func():
				var id := item_at(gid, Vector2i(x,y))
				if id >= 0 and Input.is_key_pressed(KEY_SHIFT): quick_transfer(id)
				else: select_item(id))
			cell.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
					quick_transfer(item_at(gid, Vector2i(x,y))); cell.accept_event())
			canvas.add_child(cell)
			cells.append(cell)

func _currency(rect: Rect2, large := false) -> void:
	panel(rect, Color.BLACK, Color.BLACK, 0)
	var widths := 347.0 if large else 273.0
	var left := rect.position.x + (rect.size.x - widths) * 0.5
	var values := ["1,000,000", "1,000", "1,000"] if large else ["10,000", "200", "10"]
	var advance := [146.0,107.0,94.0] if large else [114.0,90.0,72.0]
	var icon_regions := [Rect2(1403,896,24,23), Rect2(1480,896,25,23), Rect2(1546,896,25,23)]
	for i in 3:
		var text_width: float = advance[i] - 32.0
		var l := label(values[i], Rect2(left,rect.position.y+2,text_width,27), 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sprite(Rect2(left+text_width+7,rect.position.y+3,24,23), icon_regions[i])
		left += advance[i]

func _seed_items() -> void:
	var names := ["Amber tonic","Golden tonic","Azure vial","Blue elixir","Emerald tonic","Venom flask","Ember stone","Moonflower","Moonflower","Moonflower","Blue draught","Azure potion","Spirit essence","Arcane tincture","Ruby extract","Crimson vial"]
	for i in 16:
		var pos := Vector2i(i,0) if i < 10 else Vector2i(i-10,1)
		var count := 42 if i == 6 else (10 if i == 11 else (100 if i == 13 else (1000 if i == 15 else 1)))
		_add_item(names[i], pos, Vector2i.ONE, count)
	_add_item("Pumpkin", Vector2i(0,2), Vector2i(2,2),35)
	_add_item("Citrine ring", Vector2i(2,2), Vector2i.ONE)
	_add_item("Golden ring", Vector2i(3,2), Vector2i.ONE)
	_add_item("Ironwood axe", Vector2i(4,2), Vector2i(2,3))
	_add_item("Leather armor", Vector2i(8,1), Vector2i(2,4))
	_add_item("Ancient wood", Vector2i(0,4), Vector2i(2,2))
	_add_item("Gold ingots", Vector2i(2,4), Vector2i(2,2),2)

func _add_item(title: String, pos: Vector2i, span: Vector2i, amount := 1) -> void:
	items.append({"name":title,"grid":0,"cell":pos,"span":span,"amount":amount,"region":Rect2(Vector2(606,779)+Vector2(pos)*CELL, Vector2(span)*CELL)})

func item_at(grid_id: int, pos: Vector2i) -> int:
	for i in items.size():
		var item: Dictionary = items[i]
		if int(item.grid) == grid_id and Rect2i(item.cell,item.span).has_point(pos): return i
	return -1

func can_place(id: int, grid_id: int, pos: Vector2i) -> bool:
	if id < 0 or id >= items.size() or grid_id < 0 or grid_id >= grids.size(): return false
	var span: Vector2i = items[id].span
	var dim: Vector2i = grids[grid_id].dim
	if pos.x < 0 or pos.y < 0 or pos.x + span.x > dim.x or pos.y + span.y > dim.y: return false
	for y in span.y:
		for x in span.x:
			var hit := item_at(grid_id,pos+Vector2i(x,y))
			if hit >= 0 and hit != id: return false
	return true

func move_item(id: int, grid_id: int, pos: Vector2i) -> bool:
	if not can_place(id,grid_id,pos): return false
	items[id].grid = grid_id
	items[id].cell = pos
	_refresh_art()
	select_item(id)
	return true

func quick_transfer(id: int) -> bool:
	if id < 0 or id >= items.size(): return false
	var target := 1 if int(items[id].grid) == 0 else 0
	var dim: Vector2i = grids[target].dim
	for y in dim.y:
		for x in dim.x:
			if move_item(id,target,Vector2i(x,y)): return true
	selected_info.text = "No space available\n没有足够的连续格位"
	return false

func select_item(id: int) -> void:
	selected = id
	selection_mark.visible = id >= 0
	if id < 0:
		selected_info.text = ""
		return
	var item: Dictionary = items[id]
	selection_mark.position = grids[int(item.grid)].origin + Vector2(item.cell) * CELL
	selection_mark.size = Vector2(item.span) * CELL
	var source := "任务物品 · 本次实际拾取。\n接入电池时会从背包消耗电池。" if item.has("field_id") else "示例物品，不计入关卡任务。"
	selected_info.text = "%s\n\n%d × %d  ·  Quantity %d\n\n拖动：移动物品\n右键 / Shift + 点击：快速转移\n%s" % [item.name,item.span.x,item.span.y,item.amount,source]

func _refresh_art() -> void:
	for node in art_nodes: node.queue_free()
	art_nodes.clear()
	for item in items:
		var pos: Vector2 = grids[int(item.grid)].origin + Vector2(item.cell) * CELL
		var picture: Control
		if item.has("field_id"):
			picture = field_item_art(item,Rect2(pos,Vector2(item.span)*CELL),item_layer)
		else:
			picture = sprite(Rect2(pos,Vector2(item.span)*CELL), item.region, item_layer)
		art_nodes.append(picture)
	for cell in cells:
		var id := item_at(cell.grid_id,cell.cell)
		cell.tooltip_text = items[id].name + " · 拖放 / 右键转移" if id >= 0 else "空格位"

func _equipment_info(item_name: String) -> void:
	selected_info.text = item_name + "\n\n装备展示槽\n此处复现参考图装备布局。\n不会更换原角色或动作。"

func _show_abilities() -> void:
	selected_info.text = "ABILITIES\n\nWASD  ·  移动\nShift  ·  疾跑\nSpace  ·  跳跃 / 翻越\nC  ·  蹲下 / 滑铲\nV  ·  翻滚\nQ  ·  换肩"

func _toggle_details() -> void:
	details_open = not details_open
	details_panel.visible = details_open

func set_field_state(state: Dictionary) -> void:
	field_state = state
	if state.has("inventory_manifest"):
		_sync_field_items(state.inventory_manifest)
	var cargo := int(state.get("supplies",0))
	var battery := "已接入" if bool(state.get("powered",false)) else ("1/1" if bool(state.get("battery",false)) else "0/1")
	var stats: Dictionary = state.get("player_stats",{})
	var live_stats := "    生命 %d/%d    体力 %d/%d" % [int(stats.get("health",0)),int(stats.get("max_health",0)),ceili(float(stats.get("energy",0))),int(stats.get("max_energy",0))] if not stats.is_empty() else ""
	var text := "Tab / Esc 返回行动     ·     拖放移动物品     ·     右键快速转移          FIELD 07  实际物资 %d/2    电池 %s%s          其余属性 / 货币 / 装备仅为参考展示" % [cargo,battery,live_stats]
	if text != _last_field_text:
		_last_field_text = text
		status_line.text = text

func field_item_count() -> int:
	var count := 0
	for item in items:
		if item.has("field_id"): count += 1
	return count

func field_item_index(field_id: String) -> int:
	for i in items.size():
		if str(items[i].get("field_id","")) == field_id: return i
	return -1

func _sync_field_items(manifest: Array) -> void:
	var ids: Array[String] = []
	for record in manifest: ids.append(str(record.field_id))
	ids.sort()
	var signature := ",".join(ids)
	if signature == _field_signature: return
	_field_signature = signature
	for i in range(items.size()-1,-1,-1):
		if items[i].has("field_id") and not str(items[i].field_id) in ids:
			items.remove_at(i)
	for record in manifest:
		if field_item_index(str(record.field_id)) >= 0: continue
		var item := {"field_id":str(record.field_id),"name":str(record.name),"kind":str(record.kind),"grid":1,"cell":Vector2i(-2,-2),"span":Vector2i.ONE,"amount":1}
		items.append(item)
		var id := items.size()-1
		var placed := false
		for grid in [1,2,3,4,5,0]:
			var dim: Vector2i = grids[grid].dim
			for y in dim.y:
				for x in dim.x:
					if not placed and can_place(id,grid,Vector2i(x,y)):
						item.grid = grid
						item.cell = Vector2i(x,y)
						placed = true
			if placed: break
		# The existing grids have more free cells than the three actual quest items.
		if not placed: push_error("No free inventory cell for actual mission item "+str(record.field_id))
	if is_instance_valid(field_pack_label):
		field_pack_label.text = "实际拾取 %d 件 · 可拖放" % field_item_count()
	select_item(-1)
	_refresh_art()

func field_item_art(item: Dictionary, rect: Rect2, parent: Control = null) -> Control:
	var art := Control.new()
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var battery: bool = item.kind == "battery"
	art.draw.connect(func():
		art.draw_style_box(style(Color("1c302b"),Color("78a793"),2),Rect2(Vector2(3,3),art.size-Vector2(6,6)))
		if battery:
			art.draw_rect(Rect2(21,10,18,29),Color("bfd0c4"),false,2)
			art.draw_rect(Rect2(26,6,8,4),Color("bfd0c4"))
			art.draw_line(Vector2(31,14),Vector2(26,26),Color("d5c495"),2,true)
			art.draw_line(Vector2(26,26),Vector2(34,23),Color("d5c495"),2,true)
			art.draw_line(Vector2(34,23),Vector2(29,35),Color("d5c495"),2,true)
		else:
			art.draw_rect(Rect2(14,12,32,26),Color("c4cbbf"),false,2)
			art.draw_line(Vector2(14,20),Vector2(46,20),Color("c4cbbf"),2,true)
			art.draw_line(Vector2(27,18),Vector2(33,18),Color("d5c495"),3,true))
	var short := "电池" if battery else ("物资 A" if item.field_id == "supply_a" else "物资 B")
	var title := label(short,Rect2(3,41,54,16),12,PAPER,true,art)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if parent != null: parent.add_child(art)
	return art
