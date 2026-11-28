extends Control
## Editable, interactive reference reconstruction. All geometry and text are native UI.
## Sample inventory illustrations are original vectors; real equipment stays separate.
signal armor_slot_selected(slot: String)
signal armor_drop_requested(slot: String)
signal close_requested
signal weapon_equip_requested(kind: String)
signal weapon_stow_requested(hand: String)
signal weapon_move_requested(id: String, grid: int, cell: Vector2i)
signal weapon_grip_requested

const DESIGN := Vector2(2560, 1440)
const CELL := 60
const WEAPON_GRID := 3
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
const WEAPON_NAMES := {FirearmItem.ID:FirearmItem.NAME,FirearmItem.PULSE_ID:FirearmItem.PULSE_NAME,FirearmItem.PRISM_ID:FirearmItem.PRISM_NAME,"sword":"裂光剑", "axe":"断层斧", "spear":"脉冲长矛", "shield":"棱面盾"}
const INK := Color("#111d23a8")
const PAPER := Color("f4f4f4")
const MUTED := Color("c7d3d6")
const FOOTER_TEXT := Color("e8eeec")
const FOOTER_FEEDBACK := Color("d4e7dc")
const LINE := Color("#86a9b04a")
const ACCENT := Color("#a2d5d0b8")
const GLASS_EDGE := Color("#9fc1ca73")
const GLASS_BUTTON := Color("#293e49bf")
const GLASS_HOVER := Color("#3a5965e0")
const GLASS_ACTIVE := Color("#39685de8")
const GLASS_FOCUS := Color("b8f0e2")
const ARMOR_SLOT_IDS := {"Helmet":"helmet", "Shoulder L":"shoulder_l", "Shoulder R":"shoulder_r", "Chest":"chest", "Glove L":"glove_l", "Glove R":"glove_r", "Belt":"belt", "Trousers":"legs", "Boots":"boots"}
const ARMOR_SLOT_NAMES := {"helmet":"头盔", "shoulder_l":"左肩", "shoulder_r":"右肩", "chest":"胸甲", "glove_l":"左手", "glove_r":"右手", "belt":"腰带", "legs":"护腿", "boots":"战靴"}
var regular: Font = preload("res://assets/ui/wenrexa/Play-Regular.ttf")
var bold: Font = preload("res://assets/ui/wenrexa/Play-Bold.ttf")
var chinese: Font = preload("res://assets/ui/NotoSansSC.otf")
var _sample_art := preload("res://scripts/ui/sample_inventory_art.gd").new()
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
var armor_slot: Button
var armor_slot_art: Control
var armor_slot_label: Label
var armor_drop: Button
var armor_slots: Dictionary = {}
var armor_slot_arts: Dictionary = {}
var armor_slot_labels: Dictionary = {}
var armor_summary: Label
var selected_armor_slot := "chest"
var _armor_details_visible := false
var _armor_signature := ""
var weapon_slots: Dictionary = {}
var weapon_slot_arts: Dictionary = {}
var weapon_slot_labels: Dictionary = {}
var weapon_action: Button
var weapon_grip: Button
var weapon_pack_label: Label
var selected_weapon := ""
var selected_weapon_hand := ""
var _weapon_details_visible := false
var _melee_signature := ""
var _weapon_feedback := ""
var _weapon_feedback_until := 0
var _next_sample_drag_id := 0

class WeaponSlot extends Button:
	var host: Control
	var hand := "main"
	func _get_drag_data(_at: Vector2) -> Variant:
		var id: int = host.weapon_index_for_hand(hand)
		if id < 0: return null
		host.select_weapon_slot(hand)
		var preview: Control = host.weapon_item_art(host.items[id], Rect2(0,0,75,135))
		preview.modulate.a = 0.82
		set_drag_preview(preview)
		return host.drag_payload(id)
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		var id: int = host.resolve_drag_payload(data)
		if id < 0 or id >= host.items.size(): return false
		var item: Dictionary = host.items[id]
		return item.has("weapon_id") and not bool(item.get("equipped",false)) and ((str(item.kind) in ["shield","sword_off"]) == (hand == "off"))
	func _drop_data(_at: Vector2, data: Variant) -> void:
		if _can_drop_data(_at, data):
			host.request_weapon_equip(host.resolve_drag_payload(data))

class GridCell extends Button:
	var host: Control
	var grid_id: int
	var cell := Vector2i.ZERO
	func _get_drag_data(_at: Vector2) -> Variant:
		var id: int = host.item_at(grid_id, cell)
		if id < 0: return null
		host.select_item(id)
		var item: Dictionary = host.items[id]
		if item.has("weapon_id"):
			var weapon_preview: Control = host.weapon_item_art(item,Rect2(Vector2.ZERO,Vector2(item.span)*32.0))
			weapon_preview.modulate.a = 0.82
			set_drag_preview(weapon_preview)
			return host.drag_payload(id)
		if item.has("field_id"):
			var field_preview: Control = host.field_item_art(item,Rect2(Vector2.ZERO,Vector2(60,60)))
			field_preview.modulate.a = 0.82
			set_drag_preview(field_preview)
			return host.drag_payload(id)
		var size_px := Vector2(item.span) * 45.0
		var preview: Control = host.sample_item_art(item, Rect2(Vector2.ZERO,size_px))
		preview.custom_minimum_size = size_px
		preview.modulate.a = 0.82
		set_drag_preview(preview)
		return host.drag_payload(id)
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return host.can_place(host.resolve_drag_payload(data), grid_id, cell)
	func _drop_data(_at: Vector2, data: Variant) -> void:
		if _can_drop_data(_at, data):
			host.move_item(host.resolve_drag_payload(data), grid_id, cell)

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
	_build_backdrop()
	add_child(canvas)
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
	status_line = label("", Rect2(202, 1360, 2264, 34), 22, FOOTER_TEXT, false, overlay_layer)
	status_line.add_theme_color_override("font_outline_color", Color("253139"))
	status_line.add_theme_constant_override("outline_size", 2)
	close_button = button("×", Rect2(2420, 134, 44, 42), func(): close_requested.emit(), canvas, 30)
	close_button.tooltip_text = "返回行动 / Tab / Esc"
	_seed_items()
	_refresh_art()
	_update_scale()
	get_viewport().size_changed.connect(_update_scale)
	set_field_state({})
	visibility_changed.connect(func():
		if not visible:
			_cancel_owned_drag()
			selected_info.text = ""; selection_mark.hide(); selected = -1
		elif _armor_details_visible: _show_armor_details()
		elif _weapon_details_visible: _show_weapon_details())

func focus_for_controller() -> void:
	# Re-enter at the selected armor slot without changing the selected slot.
	var target: Button = armor_slots.get(selected_armor_slot, close_button)
	if is_instance_valid(target) and target.is_visible_in_tree(): target.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo: return
	var choices := {FirearmItem.HOTKEY:FirearmItem.ID,KEY_1:"sword",KEY_2:"axe",KEY_3:"spear",KEY_4:"shield"}
	if choices.has(event.physical_keycode):
		var kind: String = choices[event.physical_keycode]
		var id := weapon_item_index(kind)
		if id >= 0:
			select_item(id)
			weapon_equip_requested.emit(kind)
	elif event.physical_keycode == KEY_F:
		weapon_stow_requested.emit("main")
		weapon_stow_requested.emit("off")
	else: return
	get_viewport().set_input_as_handled()

func _update_scale() -> void:
	var viewport := get_viewport_rect().size
	var factor := minf(viewport.x / DESIGN.x, viewport.y / DESIGN.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (viewport - DESIGN * factor) * 0.5

func style(fill: Color, border: Color, width := 1, radius := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	return s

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
	b.add_theme_stylebox_override("normal", style(GLASS_BUTTON, GLASS_EDGE, 1, 5))
	b.add_theme_stylebox_override("hover", style(GLASS_HOVER, Color("9bc6cb"), 1, 5))
	b.add_theme_stylebox_override("pressed", style(GLASS_ACTIVE, Color("b5d8cd"), 1, 5))
	b.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GLASS_FOCUS, 2, 5))
	b.pressed.connect(action)
	(parent if parent != null else canvas).add_child(b)
	return b

func header(text: String, rect: Rect2) -> void:
	# Plain section text: no local backing, border, or top stripe.
	label(text, Rect2(rect.position + Vector2(18, 12), rect.size - Vector2(36, 16)), 30)

func sample_item_art(item: Dictionary, rect: Rect2) -> Control:
	var art: TextureRect = _sample_art.make(str(item.sample_art), rect)
	if int(item.amount) > 1:
		var px := 22 if minf(rect.size.x, rect.size.y) >= CELL else 16
		var count := label(str(item.amount), Rect2(Vector2(2,rect.size.y-38),Vector2(rect.size.x-5,36)), px, PAPER, true, art)
		count.name = "SampleCount"
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.add_theme_color_override("font_outline_color", Color("253139"))
		count.add_theme_constant_override("outline_size", 2)
	return art

func _build_backdrop() -> void:
	var bg := ColorRect.new()
	bg.name = "SceneDimmer"
	# Fit the viewport, not the letterboxed layout canvas: no visible dark bands.
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec2 d = (UV - vec2(0.52, 0.47)) * vec2(1.35, 1.0);
	float vignette = smoothstep(0.12, 0.78, length(d));
	float light = 1.0 - smoothstep(0.0, 1.0, UV.y);
	COLOR = vec4(mix(vec3(0.025, 0.065, 0.077), vec3(0.077, 0.14, 0.16), light), 0.50 + 0.19 * vignette);
}
"""
	var material_bg := ShaderMaterial.new()
	material_bg.shader = shader
	bg.material = material_bg
	add_child(bg)

func _build_details() -> void:
	header("DETAILS · 示例", Rect2(202, 193, 372, 65))
	details_panel = Control.new()
	details_panel.name = "DetailsContent"
	details_panel.position = Vector2(202, 261)
	details_panel.size = Vector2(372, 920)
	details_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(details_panel)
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

func _build_inventory() -> void:
	header("INVENTORY · 护甲 / 武器", Rect2(590, 193, 634, 65))
	var level := label("示例等级 70", Rect2(622, 286, 180, 31), 20)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var attrs := [["Strength:", "+710"], ["Dexterity:", "+200"], ["Intelligence:", "+147"], ["Vitality:", "+3500"]]
	for i in attrs.size():
		label(attrs[i][0], Rect2(622, 330 + i * 24, 130, 27), 18, MUTED)
		var value := label(attrs[i][1], Rect2(744, 330 + i * 24, 58, 27), 18, PAPER, true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var props := label("示例属性", Rect2(622, 462, 180, 29), 20)
	props.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label("Damage:", Rect2(622, 508, 111, 24), 16, MUTED)
	var damage := label("+680.412", Rect2(722, 508, 80, 24), 16, Color("38ec40"))
	damage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("Speed Attack", Rect2(622, 532, 180, 24), 16, MUTED)
	label("+180.78/sec.", Rect2(622, 556, 180, 24), 16, PAPER, true)
	button("ABILITIES", Rect2(618, 670, 188, 39), _show_abilities).add_theme_stylebox_override("normal", style(GLASS_BUTTON, GLASS_EDGE, 1, 5))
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
		var b: Button
		if name_text in ["Flame sword", "Steel sword"]:
			var hand := "main" if name_text == "Flame sword" else "off"
			var slot := WeaponSlot.new()
			slot.host = self
			slot.hand = hand
			slot.position = rect.position
			slot.size = rect.size
			slot.add_theme_stylebox_override("hover", style(Color("253635"), Color("91c9c5"), 2))
			slot.add_theme_stylebox_override("pressed", style(Color("324940"), Color("b5d8cd"), 2))
			slot.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GLASS_FOCUS, 2, 5))
			slot.pressed.connect(func(): select_weapon_slot(hand))
			slot.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
					weapon_stow_requested.emit(hand); slot.accept_event())
			canvas.add_child(slot)
			b = slot
			weapon_slots[hand] = slot
		else:
			b = button("", rect, func(): _equipment_info(name_text))
		b.name = "Equipment_" + name_text.replace(" ", "_")
		b.add_theme_stylebox_override("normal", style(INK, Color("293333"), 2))
		if ARMOR_SLOT_IDS.has(name_text):
			var slot_id: String = ARMOR_SLOT_IDS[name_text]
			armor_slots[slot_id] = b
			b.tooltip_text = str(ARMOR_SLOT_NAMES[slot_id]) + " · 实际护甲槽"
			var compact := slot_id == "belt"
			var art_rect := Rect2(4, 19, rect.size.x - 8, rect.size.y - 40)
			var title_rect := Rect2(2, 1, rect.size.x - 4, 19)
			var status_rect := Rect2(2, rect.size.y - 20, rect.size.x - 4, 18)
			if compact:
				art_rect = Rect2(4, 8, 32, 24)
				title_rect = Rect2(38, 1, 54, 18)
				status_rect = Rect2(35, 20, 58, 17)
			var slot_art := _armor_icon(slot_id, art_rect, b)
			armor_slot_arts[slot_id] = slot_art
			var title := label(str(ARMOR_SLOT_NAMES[slot_id]), title_rect, 12 if rect.size.x < 70 or compact else 14, MUTED, true, b)
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			title.size = title_rect.size
			var slot_label := label("空", status_rect, 11 if rect.size.x < 70 or compact else 12, MUTED, true, b)
			slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slot_label.size = status_rect.size
			armor_slot_labels[slot_id] = slot_label
			if slot_id == "chest":
				# Retain chest aliases for older callers without treating it as the set.
				armor_slot = b
				armor_slot_art = slot_art
				armor_slot_label = slot_label
		elif name_text in ["Flame sword", "Steel sword"]:
			var hand := "main" if name_text == "Flame sword" else "off"
			b.name = "Equipment_MainHand" if hand == "main" else "Equipment_OffHand"
			var art := _weapon_icon("", Rect2(7,24,rect.size.x-14,rect.size.y-49), b)
			weapon_slot_arts[hand] = art
			var title := label("主手" if hand == "main" else "副手",Rect2(2,1,rect.size.x-4,20),14,MUTED,true,b)
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			title.size = Vector2(rect.size.x-4,20)
			var state_label := label("空",Rect2(2,rect.size.y-23,rect.size.x-4,21),12,MUTED,true,b)
			state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			state_label.size = Vector2(rect.size.x-4,21)
			weapon_slot_labels[hand] = state_label
		else:
			b.tooltip_text = name_text + " · 示例装备，不计入实际护甲"
			if name_text in ["Ruby ring", "Aqua ring"]:
				_sample_ring_art(Rect2(Vector2.ZERO,rect.size), Color("d75263") if name_text=="Ruby ring" else Color("43bfc0"), b)
			var sample := label("示例",Rect2(1,rect.size.y-18,rect.size.x-2,17),11,MUTED,false,b)
			sample.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sample.size = Vector2(rect.size.x-2,17)
	armor_drop = button("胸甲 · 空槽",Rect2(2069,1260,393,45),_request_armor_drop,canvas,20)
	armor_drop.disabled = true
	weapon_action = button("装备武器",Rect2(2069,1260,393,45),_request_weapon_action,canvas,20)
	weapon_action.hide()
	weapon_grip = button("装备 / 收起副手剑",Rect2(2069,1312,393,34),func(): weapon_grip_requested.emit(),canvas,17)
	weapon_grip.hide()
	_add_grid("Inventory", Vector2(606,779), Vector2i(10,6))
	_currency(Rect2(606,1145,602,30), true)
	armor_summary = label("",Rect2(590,1196,634,28),18,Color("94bcb0"),true)
	label("9 个实际护甲槽 · 2 个实际武器槽\n护甲当前只接入跌落伤害，非分部位命中",Rect2(590,1230,634,58),17,MUTED)

## Original decorative ring, shared with future sample item illustrations.
func _sample_ring_art(rect: Rect2, gem: Color, parent: Control) -> Control:
	var art := Control.new()
	art.name = "OriginalSampleRing"
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func():
		var u := art.size / 50.0
		var center := Vector2(24,24)*u
		var outline := PackedVector2Array()
		for step in 29:
			var phase := TAU*float(step)/28.0
			var radial := Vector2(13.9*cos(phase),8.9*sin(phase)).rotated(-0.48)
			outline.append(center+radial*u)
		var px := minf(u.x,u.y)
		art.draw_polyline(outline,Color("654321"),5.3*px,true)
		art.draw_polyline(outline,Color("c29a50"),3.3*px,true)
		var light := PackedVector2Array()
		for step in range(7,18): light.append(outline[step]-Vector2(0,0.7)*u)
		art.draw_polyline(light,Color("f7d793"),1.3*px,true)
		var frame := PackedVector2Array([Vector2(19,12)*u,Vector2(23,8)*u,Vector2(31,7)*u,Vector2(36,11)*u,Vector2(34,18)*u,Vector2(29,21)*u,Vector2(22,20)*u,Vector2(18,16)*u])
		art.draw_colored_polygon(frame,Color("d1a75f"))
		var stone := PackedVector2Array([Vector2(21,13)*u,Vector2(24,10)*u,Vector2(30,9)*u,Vector2(33,12)*u,Vector2(31,17)*u,Vector2(27,19)*u,Vector2(22,17)*u])
		art.draw_colored_polygon(stone,gem)
		art.draw_colored_polygon(PackedVector2Array([stone[0],stone[1],stone[2],Vector2(27,14)*u]),gem.lightened(0.5))
		art.draw_colored_polygon(PackedVector2Array([stone[2],stone[3],stone[4],stone[5],Vector2(27,14)*u]),gem.darkened(0.27))
	)
	parent.add_child(art)
	return art

func _armor_icon(slot_id: String, rect: Rect2, parent: Control) -> Control:
	var art := Control.new()
	art.name = "ArmorIcon_" + slot_id
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func(): _draw_armor_icon(art, slot_id))
	parent.add_child(art)
	return art

func _draw_armor_icon(art: Control, slot_id: String) -> void:
	# Original normalized silhouettes, independent of the sample atlas.
	var unit := minf(art.size.x / 100.0, art.size.y / 100.0)
	art.draw_set_transform((art.size - Vector2.ONE * 100.0 * unit) * 0.5, 0.0, Vector2.ONE * unit)
	var fill := Color("49726c")
	var edge := Color("a6beb1")
	var detail := Color("d5bc7c")
	match slot_id:
		"helmet":
			_draw_armor_plate(art, [Vector2(16,76),Vector2(16,36),Vector2(28,16),Vector2(72,16),Vector2(84,36),Vector2(84,76),Vector2(68,88),Vector2(62,59),Vector2(38,59),Vector2(32,88)], fill, edge)
			art.draw_line(Vector2(28,43),Vector2(72,43),detail,6,true)
			art.draw_line(Vector2(50,16),Vector2(50,34),edge,3,true)
		"shoulder_l", "shoulder_r":
			var left := slot_id == "shoulder_l"
			var shape: Array[Vector2] = [Vector2(16,71),Vector2(20,39),Vector2(38,20),Vector2(72,19),Vector2(88,42),Vector2(78,64),Vector2(49,80)]
			if not left:
				for i in shape.size(): shape[i].x = 100.0 - shape[i].x
			_draw_armor_plate(art,shape,fill,edge)
			art.draw_line(Vector2(28,48),Vector2(72,48),detail,5,true)
			art.draw_line(Vector2(32,59),Vector2(68,59),edge,3,true)
		"chest":
			_draw_armor_plate(art,[Vector2(16,20),Vector2(36,11),Vector2(64,11),Vector2(84,20),Vector2(75,48),Vector2(83,79),Vector2(50,94),Vector2(17,79),Vector2(25,48)],fill,edge)
			art.draw_line(Vector2(50,23),Vector2(50,78),edge,3,true)
			art.draw_line(Vector2(30,50),Vector2(70,50),detail,5,true)
			art.draw_line(Vector2(31,64),Vector2(69,64),edge,3,true)
		"glove_l", "glove_r":
			var shape: Array[Vector2] = [Vector2(30,9),Vector2(64,9),Vector2(68,40),Vector2(84,51),Vector2(82,66),Vector2(68,59),Vector2(67,84),Vector2(57,93),Vector2(28,86),Vector2(23,58)]
			if slot_id == "glove_r":
				for i in shape.size(): shape[i].x = 100.0 - shape[i].x
			_draw_armor_plate(art,shape,fill,edge)
			art.draw_line(Vector2(31,29),Vector2(65,29),detail,5,true)
			art.draw_line(Vector2(36,65),Vector2(36,81),edge,3,true)
			art.draw_line(Vector2(48,66),Vector2(48,84),edge,3,true)
		"belt":
			_draw_armor_plate(art,[Vector2(5,29),Vector2(95,29),Vector2(92,72),Vector2(8,72)],fill,edge)
			art.draw_rect(Rect2(35,27,30,47),detail,false,5)
			art.draw_line(Vector2(50,37),Vector2(50,63),detail,4,true)
		"legs":
			_draw_armor_plate(art,[Vector2(23,8),Vector2(77,8),Vector2(82,40),Vector2(74,94),Vector2(53,94),Vector2(50,49),Vector2(46,94),Vector2(25,94),Vector2(18,40)],fill,edge)
			art.draw_line(Vector2(25,26),Vector2(75,26),detail,5,true)
			art.draw_line(Vector2(27,65),Vector2(44,65),edge,5,true)
			art.draw_line(Vector2(56,65),Vector2(73,65),edge,5,true)
		"boots":
			_draw_armor_plate(art,[Vector2(18,13),Vector2(42,13),Vector2(43,64),Vector2(49,77),Vector2(46,90),Vector2(8,90),Vector2(9,77),Vector2(18,64)],fill,edge)
			_draw_armor_plate(art,[Vector2(58,13),Vector2(82,13),Vector2(82,64),Vector2(91,77),Vector2(92,90),Vector2(54,90),Vector2(51,77),Vector2(57,64)],fill,edge)
			art.draw_line(Vector2(20,39),Vector2(40,39),detail,5,true)
			art.draw_line(Vector2(60,39),Vector2(80,39),detail,5,true)

func _draw_armor_plate(art: Control, vertices: Array[Vector2], fill: Color, edge: Color) -> void:
	var outline := PackedVector2Array(vertices)
	art.draw_colored_polygon(outline, fill)
	outline.append(outline[0])
	art.draw_polyline(outline, edge, 3.0, true)

func _build_backpacks() -> void:
	var packs := [["Backpack 6x4",Rect2(1256,193,393,65),Rect2(1256,261,393,666),Vector2(1273,280),Vector2i(6,10),Rect2(1272,891,361,30)], ["Backpack 6x4",Rect2(1256,943,393,66),Rect2(1256,1012,393,304),Vector2(1273,1031),Vector2i(6,4),Rect2(1272,1280,361,30)], ["Backpack 10x6",Rect2(1665,193,634,65),Rect2(1665,261,634,425),Vector2(1682,280),Vector2i(10,6),Rect2(1681,650,602,30)], ["Backpack 6x6",Rect2(1665,700,393,66),Rect2(1665,769,393,425),Vector2(1682,788),Vector2i(6,6),Rect2(1681,1158,361,30)], ["Backpack 6x2",Rect2(2072,700,393,66),Rect2(2072,769,393,186),Vector2(2088,788),Vector2i(6,2),Rect2(2087,919,361,30)]]
	for index in packs.size():
		var pack: Array = packs[index]
		header("FIELD / 任务背包" if index == 0 else ("ARMORY / 武器背包" if index == 2 else pack[0]), pack[1])
		_add_grid(pack[0], pack[3], pack[4])
		if index == 0:
			field_pack_label = label("实际拾取 0 件 · 可拖放",pack[5],18,Color("94bcb0"))
		elif index == 2:
			weapon_pack_label = label("10 × 6 · 真实占格 · 双击装备",pack[5],17,Color("a3d6d3"))
		else: _currency(pack[5])

func _add_grid(title: String, origin: Vector2, dim: Vector2i) -> void:
	var gid := grids.size()
	grids.append({"name": title, "origin": origin, "dim": dim})
	for y in dim.y:
		for x in dim.x:
			var cell := GridCell.new()
			cell.host = self
			cell.grid_id = gid
			cell.cell = Vector2i(x,y)
			cell.name = "Cell_%d_%d_%d" % [gid,x,y]
			cell.position = origin + Vector2(x,y) * CELL
			cell.size = Vector2(CELL,CELL)
			var grid_style := style(Color("#172a3438"), LINE, 0)
			grid_style.border_width_left = 2
			grid_style.border_width_top = 2
			grid_style.border_width_right = 2 if x == dim.x - 1 else 0
			grid_style.border_width_bottom = 2 if y == dim.y - 1 else 0
			cell.add_theme_stylebox_override("normal", grid_style)
			cell.add_theme_stylebox_override("hover", style(GLASS_HOVER, Color("9bc6cb"), 2))
			cell.add_theme_stylebox_override("pressed", style(GLASS_ACTIVE, Color("b5d8cd"), 2))
			cell.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GLASS_FOCUS, 2))
			cell.pressed.connect(func():
				var id := item_at(gid, Vector2i(x,y))
				if id >= 0 and Input.is_key_pressed(KEY_SHIFT): quick_transfer(id)
				else: select_item(id))
			cell.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.pressed:
					if event.button_index == MOUSE_BUTTON_RIGHT:
						quick_transfer(item_at(gid, Vector2i(x,y))); cell.accept_event()
					elif event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
						request_weapon_equip(item_at(gid, Vector2i(x,y))); cell.accept_event())
			canvas.add_child(cell)
			cells.append(cell)

func _currency(rect: Rect2, large := false) -> void:
	var widths := 347.0 if large else 273.0
	var left := rect.position.x + (rect.size.x - widths) * 0.5
	var values := ["示例", "—", "—"] # No live currency system is bound to this reference row.
	var advance := [146.0,107.0,94.0] if large else [114.0,90.0,72.0]
	for i in 3:
		var text_width: float = advance[i] - 32.0
		var l := label(values[i], Rect2(left,rect.position.y+2,text_width,27), 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_currency_symbol(Vector2(left+text_width+7,rect.position.y+3),i)
		left += advance[i]


func _currency_symbol(origin: Vector2, tier: int) -> void:
	# Original small stacked counters. Geometry, not a crop of the sample artwork.
	var icon := Control.new()
	icon.name = "CurrencyCounter_%d_%d" % [roundi(origin.x),roundi(origin.y)]
	icon.position = origin
	icon.size = Vector2(24,23)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face: Color = [Color("d9e4e7"), Color("f1a754"), Color("ebcf52")][tier]
	icon.draw.connect(func():
		_draw_counter_stack(icon,Vector2(15.5,6),Vector2(5.4,2.6),6,face)
		_draw_counter_stack(icon,Vector2(8,12),Vector2(5.0,2.4),3,face)
	)
	canvas.add_child(icon)

func _draw_counter_stack(icon: Control, center: Vector2, radii: Vector2, height: int, face: Color) -> void:
	for layer in range(height,-1,-1):
		var points := PackedVector2Array()
		for step in 21:
			var phase := TAU*float(step)/20.0
			points.append(center+Vector2(cos(phase)*radii.x,sin(phase)*radii.y+float(layer)))
		icon.draw_colored_polygon(points,face if layer==0 else face.darkened(0.54 if layer%2 else 0.36))
		if layer==0:
			icon.draw_polyline(points,face.lightened(0.33),0.8,true)

func _seed_items() -> void:
	var names := ["Amber tonic","Golden tonic","Azure vial","Blue elixir","Emerald tonic","Venom flask","Ember stone","Moonflower","Moonflower","Moonflower","Blue draught","Azure potion","Spirit essence","Arcane tincture","Ruby extract","Crimson vial"]
	var art_ids := ["amber","gold","azure","blue","emerald","venom","ember","moon_ivory","moon_iris","moon_frost","draught","potion","spirit","arcane","ruby","crimson"]
	for i in 16:
		var pos := Vector2i(i,0) if i < 10 else Vector2i(i-10,1)
		var count := 42 if i == 6 else (10 if i == 11 else (100 if i == 13 else (1000 if i == 15 else 1)))
		_add_item(names[i], art_ids[i], pos, Vector2i.ONE, count)
	_add_item("Pumpkin", "pumpkin", Vector2i(0,2), Vector2i(2,2),35)
	_add_item("Citrine ring", "citrine", Vector2i(2,2), Vector2i.ONE)
	_add_item("Golden ring", "gold_ring", Vector2i(3,2), Vector2i.ONE)
	_add_item("Ironwood axe", "axe", Vector2i(4,2), Vector2i(2,3))
	_add_item("Leather armor", "leather", Vector2i(8,1), Vector2i(2,4))
	_add_item("Ancient wood", "wood", Vector2i(0,4), Vector2i(2,2))
	_add_item("Gold ingots", "ingots", Vector2i(2,4), Vector2i(2,2),2)

func _add_item(title: String, art_id: String, pos: Vector2i, span: Vector2i, amount := 1) -> void:
	items.append({"name":title,"grid":0,"cell":pos,"span":span,"amount":amount,"sample_art":art_id})

func _cancel_owned_drag() -> void:
	var viewport := get_viewport()
	if not viewport.gui_is_dragging(): return
	var data: Variant = viewport.gui_get_drag_data()
	if data is Dictionary and data.get("inventory_source") == get_instance_id():
		viewport.gui_cancel_drag()

func drag_payload(index: int) -> Dictionary:
	if index < 0 or index >= items.size(): return {}
	var item: Dictionary = items[index]
	var kind := "sample_drag_id"
	if item.has("weapon_id"): kind = "weapon_id"
	elif item.has("field_id"): kind = "field_id"
	elif not item.has(kind):
		_next_sample_drag_id += 1
		item[kind] = str(_next_sample_drag_id)
	return {"inventory_source":get_instance_id(), "item_kind":kind, "item_id":str(item[kind])}

func resolve_drag_payload(data: Variant) -> int:
	# Arrays are rebuilt by live manifests; a drag must retain semantic identity.
	if not data is Dictionary or data.get("inventory_source") != get_instance_id(): return -1
	var kind := str(data.get("item_kind", ""))
	var identity := str(data.get("item_id", ""))
	if kind not in ["weapon_id", "field_id", "sample_drag_id"] or identity.is_empty(): return -1
	for i in items.size():
		if items[i].has(kind) and str(items[i][kind]) == identity: return i
	return -1

func item_at(grid_id: int, pos: Vector2i) -> int:
	for i in items.size():
		var item: Dictionary = items[i]
		if int(item.grid) == grid_id and Rect2i(item.cell,item.span).has_point(pos): return i
	return -1

func can_place(id: int, grid_id: int, pos: Vector2i) -> bool:
	if id < 0 or id >= items.size() or grid_id < 0 or grid_id >= grids.size(): return false
	# Grid 3 is the canonical weapon container; the five sample/cargo grids
	# retain their original drag behavior and never mutate combat inventory.
	if items[id].has("weapon_id") != (grid_id == WEAPON_GRID): return false
	if grid_id == WEAPON_GRID and bool(field_state.get("melee",{}).get("inventory_move_locked",false)): return false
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
	if items[id].has("weapon_id"):
		weapon_move_requested.emit(str(items[id].weapon_id),grid_id,pos)
		return true
	items[id].grid = grid_id
	items[id].cell = pos
	_refresh_art()
	select_item(id)
	return true

func quick_transfer(id: int) -> bool:
	if id < 0 or id >= items.size(): return false
	if items[id].has("weapon_id"):
		request_weapon_equip(id)
		return true
	var target := 1 if int(items[id].grid) == 0 else 0
	var dim: Vector2i = grids[target].dim
	for y in dim.y:
		for x in dim.x:
			if move_item(id,target,Vector2i(x,y)): return true
	selected_info.text = "No space available\n没有足够的连续格位"
	return false

func select_item(id: int) -> void:
	_armor_details_visible = false
	_weapon_details_visible = false
	selected_weapon = ""
	selected_weapon_hand = ""
	_refresh_action_visibility()
	selected = id
	selection_mark.visible = id >= 0
	if id < 0:
		selected_info.text = ""
		return
	var item: Dictionary = items[id]
	if item.has("weapon_id"):
		selected_weapon = str(item.weapon_id)
		_weapon_details_visible = true
		selection_mark.visible = int(item.grid) >= 0
		if selection_mark.visible:
			selection_mark.position = grids[int(item.grid)].origin + Vector2(item.cell) * CELL
			selection_mark.size = Vector2(item.span) * CELL
		_show_weapon_details()
		return
	selection_mark.position = grids[int(item.grid)].origin + Vector2(item.cell) * CELL
	selection_mark.size = Vector2(item.span) * CELL
	var source := "示例物品，不计入关卡任务。"
	if item.has("field_id"):
		source = "任务物品 · 本次实际拾取。"
		if item.get("kind") == "battery":
			source += "\n接入供电控制台后消耗。"
	selected_info.text = "%s\n\n%d × %d  ·  Quantity %d\n\n拖动：移动物品\n右键 / Shift + 点击：快速转移\n%s" % [item.name,item.span.x,item.span.y,item.amount,source]

func _refresh_art() -> void:
	for node in art_nodes: node.queue_free()
	art_nodes.clear()
	for item in items:
		if int(item.grid) < 0: continue
		var pos: Vector2 = grids[int(item.grid)].origin + Vector2(item.cell) * CELL
		var picture: Control
		if item.has("weapon_id"):
			picture = weapon_item_art(item,Rect2(pos,Vector2(item.span)*CELL),item_layer)
		elif item.has("field_id"):
			picture = field_item_art(item,Rect2(pos,Vector2(item.span)*CELL),item_layer)
		else:
			picture = sample_item_art(item,Rect2(pos,Vector2(item.span)*CELL))
			item_layer.add_child(picture)
		art_nodes.append(picture)
	for cell in cells:
		var id := item_at(cell.grid_id,cell.cell)
		cell.tooltip_text = str(items[id].name) + (" · 真实武器 · 双击装备 / 拖放" if items[id].has("weapon_id") else " · 拖放 / 右键转移") if id >= 0 else ("武器专用空格位" if cell.grid_id == WEAPON_GRID else "空格位")

func _equipment_info(item_name: String) -> void:
	if ARMOR_SLOT_IDS.has(item_name):
		select_armor_slot(str(ARMOR_SLOT_IDS[item_name]))
		return
	_armor_details_visible = false
	_weapon_details_visible = false
	_refresh_action_visibility()
	selected = -1
	selection_mark.hide()
	selected_info.text = item_name + "\n\n示例装备展示槽\n不计入 9 个实际护甲槽。\n不参与当前伤害或装备系统。"

func select_armor_slot(slot: String) -> void:
	if not ARMOR_SLOT_NAMES.has(slot): return
	selected_armor_slot = slot
	_armor_details_visible = true
	_weapon_details_visible = false
	_refresh_action_visibility()
	selected = -1
	selection_mark.hide()
	_refresh_armor_slots()
	_show_armor_details()
	armor_slot_selected.emit(slot)

func _armor_record(slot: String) -> Dictionary:
	var armor: Dictionary = field_state.get("armor", {})
	var slots: Dictionary = armor.get("slots", {})
	if slots.has(slot): return slots[slot]
	# Old chest-only state remains readable; other missing slots are empty.
	if slot == "chest" and not armor.has("slots"): return armor
	return {}

func _request_armor_drop() -> void:
	if not bool(_armor_record(selected_armor_slot).get("equipped", false)): return
	armor_drop_requested.emit(selected_armor_slot)

func _refresh_armor_slots() -> void:
	var armor: Dictionary = field_state.get("armor", {})
	var signature := JSON.stringify(armor) + "|" + selected_armor_slot
	if signature == _armor_signature: return
	_armor_signature = signature
	var count := 0
	var durability := 0
	var maximum := 0
	for slot in armor_slots:
		var record := _armor_record(slot)
		var equipped := bool(record.get("equipped", false))
		var broken := equipped and bool(record.get("broken", int(record.get("durability", 0)) <= 0))
		var b: Button = armor_slots[slot]
		var art: Control = armor_slot_arts[slot]
		var slot_label: Label = armor_slot_labels[slot]
		art.visible = equipped
		art.modulate = Color("b97d6d") if broken else Color.WHITE
		var current := int(record.get("durability", 0))
		var capacity := int(record.get("max_durability", 0))
		var item_name := str(record.get("name", ARMOR_SLOT_NAMES[slot]))
		slot_label.text = ("损坏" if broken else "已装") + "%d/%d" % [current,capacity] if equipped else "空"
		slot_label.add_theme_color_override("font_color", Color("d9947c") if broken else (Color("b6d7c4") if equipped else MUTED))
		var border := Color("d5bc7c") if slot == selected_armor_slot else (Color("73978a") if equipped else Color("293333"))
		b.add_theme_stylebox_override("normal", style(Color("1b2926") if equipped else INK, border, 2))
		b.tooltip_text = "%s · %s\n耐久 %d / %d\n当前只接入跌落伤害，非分部位命中" % [item_name, "已损坏" if broken else ("已装备" if equipped else "未装备"), current, capacity]
		if equipped:
			count += 1
			durability += current
			maximum += capacity
	var picked := _armor_record(selected_armor_slot)
	var picked_name := str(picked.get("name", ARMOR_SLOT_NAMES[selected_armor_slot]))
	armor_drop.disabled = not bool(picked.get("equipped", false))
	armor_drop.text = ("卸下 %s · DROP" if not armor_drop.disabled else "%s · 空槽") % picked_name
	armor_drop.tooltip_text = ("只卸下所选的 %s，保留当前耐久并放回地面。" if not armor_drop.disabled else "%s 尚未装备，无法卸下。") % picked_name
	var reduction := float(armor.get("total_absorption", armor.get("absorption", 0.0) if count > 0 and durability > 0 else 0.0))
	armor_summary.text = "实际护甲 %d/9 · 总耐久 %d/%d · 跌落减伤 %.1f%%" % [int(armor.get("equipped_count",count)), int(armor.get("total_durability",durability)), int(armor.get("total_max_durability",maximum)), reduction*100.0]
	if _armor_details_visible: _show_armor_details()

func _show_armor_details() -> void:
	var armor: Dictionary = field_state.get("armor", {})
	var record := _armor_record(selected_armor_slot)
	var equipped := bool(record.get("equipped", false))
	var item_name := str(record.get("name", ARMOR_SLOT_NAMES[selected_armor_slot]))
	if not equipped:
		selected_info.text = "%s · 实际护甲槽\n\n未装备。\n对应地面拾取点按住 E 拾取并穿戴。\n点击其他护甲槽可切换卸下对象。\n\n当前只接入跌落伤害，非分部位命中" % item_name
		return
	var current := int(record.get("durability", 0))
	var capacity := int(record.get("max_durability", 0))
	var broken := bool(record.get("broken", current <= 0))
	var reduction := float(record.get("absorption", 0.0))
	var total := float(armor.get("total_absorption", reduction if not broken else 0.0))
	selected_info.text = "%s · %s\n部位：%s\n耐久 %d / %d\n本件跌落减伤系数 %.1f%%\n全套当前跌落减伤 %.1f%%\n%s\n当前只接入跌落伤害，非分部位命中" % [item_name, "已损坏" if broken else "已装备", ARMOR_SLOT_NAMES[selected_armor_slot], current, capacity, reduction*100.0, total*100.0, "耐久耗尽，本件不再减伤。" if broken else "吸收伤害时消耗耐久。"]

func _show_abilities() -> void:
	_armor_details_visible = false
	_weapon_details_visible = false
	_refresh_action_visibility()
	selected_info.text = "ABILITIES\n左键攻击 · 右键格挡\n1 剑 / 2 斧 / 3 矛 / 4 盾\nI / O 检查武器 / 盾牌\nF 收起 · T 格挡训练\nWASD 移动 · Shift 疾跑\nSpace 跳跃 / 翻越\nC 蹲下 / 滑铲 · V 翻滚 · Q 换肩"

func _toggle_details() -> void:
	details_open = not details_open
	details_panel.visible = details_open

func set_field_state(state: Dictionary) -> void:
	field_state = state
	var armor: Dictionary = state.get("armor", {})
	var slot := str(armor.get("selected_slot", selected_armor_slot))
	if ARMOR_SLOT_NAMES.has(slot): selected_armor_slot = slot
	if is_instance_valid(armor_slot): _refresh_armor_slots()
	_sync_weapon_items(state.get("melee",{}))
	if state.has("inventory_manifest"):
		_sync_field_items(state.inventory_manifest)
	var progress := _field_footer_progress(state)
	var mission_copy := "  ·  FIELD 07 " + progress if not progress.is_empty() else ""
	var stats: Dictionary = state.get("player_stats",{})
	var live_stats := "  ·  生命 %d/%d  体力 %d/%d" % [int(stats.get("health",0)),int(stats.get("max_health",0)),ceili(float(stats.get("energy",0))),int(stats.get("max_energy",0))] if not stats.is_empty() else ""
	var text := "Tab / Esc 返回行动  ·  拖放移动  ·  右键：转移物品 / 装备武器%s%s  ·  戒指/属性/货币为示例" % [mission_copy,live_stats]
	var has_feedback := not _weapon_feedback.is_empty() and Time.get_ticks_msec() < _weapon_feedback_until
	if has_feedback: text = _weapon_feedback + "  ·  武器格双击装备 / 装备槽右键收起  ·  Tab / Esc 返回行动"
	if text != _last_field_text:
		_last_field_text = text
		status_line.text = text
		status_line.add_theme_color_override("font_color",FOOTER_FEEDBACK if has_feedback else FOOTER_TEXT)

func _field_footer_progress(state: Dictionary) -> String:
	if bool(state.get("survey_run", false)):
		return "观测点 %d/2" % int(state.get("survey_count", 0))
	if bool(state.get("relay_run", false)):
		return "中继记录 %d/1" % int(state.get("supplies", 0))
	# Depot, Floodway and both Ridge contracts already publish their own
	# live objective detail; their generic `powered` does not mean a battery.
	if state.has("objective_detail"):
		return str(state.get("objective_detail", ""))
	if not (state.has("supplies") and state.has("battery")):
		return ""
	# Training and the first recovery sortie both really use two crates and a cell.
	var battery := "已接入" if bool(state.get("powered", false)) else ("1/1" if bool(state.get("battery", false)) else "0/1")
	return "实际物资 %d/2    电池 %s" % [int(state.get("supplies", 0)), battery]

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
		for grid in [1,2,4,5,0]:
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
	if not _armor_details_visible and not _weapon_details_visible: select_item(-1)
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
	var short := str({"supply_a": "物资 A", "supply_b": "物资 B"}.get(item.field_id, item.name))
	var title := label(short,Rect2(3,41,54,16),12,PAPER,true,art)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if parent != null: parent.add_child(art)
	return art

func show_weapon_feedback(message: String) -> void:
	_weapon_feedback = message
	_weapon_feedback_until = Time.get_ticks_msec() + 3200
	set_field_state(field_state)

func weapon_item_index(id: String) -> int:
	if id.is_empty(): return -1
	for i in items.size():
		if str(items[i].get("weapon_id", "")) == id: return i
	return -1

func weapon_index_for_hand(hand: String) -> int:
	var melee: Dictionary = field_state.get("melee", {})
	var kind := str(melee.get("off_hand" if hand == "off" else "main_hand", ""))
	if kind.is_empty(): return -1
	for i in items.size():
		if items[i].has("weapon_id") and str(items[i].kind) == kind and bool(items[i].get("equipped",false)): return i
	return -1

func _sync_weapon_items(melee: Dictionary) -> void:
	# Mirror only the authoritative melee manifest. Equipped items keep their
	# identity here, but grid=-1 means they occupy no backpack cells.
	var snapshot := {"items":melee.get("items",[]),"main_hand":melee.get("main_hand",""),"off_hand":melee.get("off_hand",""),"dual_wield":melee.get("dual_wield",false)}
	var signature := JSON.stringify(snapshot)
	if signature == _melee_signature: return
	_melee_signature = signature
	var previous_item: Dictionary = items[selected] if selected >= 0 and selected < items.size() else {}
	for i in range(items.size()-1,-1,-1):
		if items[i].has("weapon_id"): items.remove_at(i)
	for record in melee.get("items", []):
		var item: Dictionary = record.duplicate(true)
		item.weapon_id = str(record.id)
		item.amount = 1
		if bool(item.get("equipped",false)): item.grid = -1
		items.append(item)
	_refresh_weapon_slots()
	_refresh_art()
	if _weapon_details_visible:
		selected = weapon_item_index(selected_weapon)
		_show_weapon_details()
	elif not previous_item.is_empty() and not previous_item.has("weapon_id"):
		selected = items.find(previous_item)

func _refresh_weapon_slots() -> void:
	var melee: Dictionary = field_state.get("melee", {})
	var dual_wield := bool(melee.get("dual_wield",false))
	var occupied := 0
	for item in items:
		if item.has("weapon_id") and int(item.grid) == WEAPON_GRID:
			occupied += int(item.span.x) * int(item.span.y)
	if is_instance_valid(weapon_pack_label):
		weapon_pack_label.text = "10 × 6 · 占用 %d/60 格 · 双击装备" % occupied
	for hand in weapon_slots:
		var kind := str(melee.get("off_hand" if hand == "off" else "main_hand", ""))
		var art: Control = weapon_slot_arts[hand]
		art.set_meta("weapon_kind", kind)
		art.visible = not kind.is_empty()
		art.modulate = Color.WHITE
		art.queue_redraw()
		var state_label: Label = weapon_slot_labels[hand]
		state_label.text = (("左手剑" if hand=="off" else "右手剑") if dual_wield else "已装备") if not kind.is_empty() else "空"
		state_label.add_theme_color_override("font_color", Color("a3d6d3") if not kind.is_empty() else MUTED)
		var slot: Button = weapon_slots[hand]
		slot.add_theme_stylebox_override("normal", style(Color("1c2b2e") if not kind.is_empty() else INK, Color("81a9ac") if not kind.is_empty() else Color("293333"),2))
		slot.tooltip_text = str(WEAPON_NAMES.get(kind,"主手空槽" if hand == "main" else "副手空槽")) + "\n拖入武器装备；拖到武器背包或右键收起。"

func _refresh_action_visibility() -> void:
	if not is_instance_valid(weapon_action): return
	armor_drop.visible = not _weapon_details_visible
	weapon_action.visible = _weapon_details_visible
	weapon_grip.visible = false
	_sync_stow_focus()

func _sync_stow_focus() -> void:
	# Keep the normal geometric focus graph unless a selected hand can stow.
	for slot: Button in weapon_slots.values():
		slot.focus_neighbor_right = NodePath()
	weapon_action.focus_neighbor_left = NodePath()
	if not weapon_action.visible or weapon_action.disabled or not _weapon_details_visible:
		return
	var slot: Button = weapon_slots.get(selected_weapon_hand)
	var index := weapon_index_for_hand(selected_weapon_hand) if slot != null else -1
	if index >= 0 and str(items[index].weapon_id) == selected_weapon:
		slot.focus_neighbor_right = slot.get_path_to(weapon_action)
		weapon_action.focus_neighbor_left = weapon_action.get_path_to(slot)

func select_weapon_slot(hand: String) -> void:
	_armor_details_visible = false
	_weapon_details_visible = true
	selected_weapon_hand = hand
	selected = weapon_index_for_hand(hand)
	selected_weapon = str(items[selected].weapon_id) if selected >= 0 else ""
	selection_mark.hide()
	_show_weapon_details()

func request_weapon_equip(id: int) -> void:
	if id < 0 or id >= items.size() or not items[id].has("weapon_id"): return
	select_item(id)
	if bool(items[id].get("equipped",false)):
		weapon_stow_requested.emit("off" if str(items[id].kind) in ["shield","sword_off"] else "main")
	else:
		weapon_equip_requested.emit(str(items[id].kind))

func _request_weapon_action() -> void:
	var id := weapon_item_index(selected_weapon)
	if id >= 0:
		request_weapon_equip(id)

func _show_weapon_details() -> void:
	_refresh_action_visibility()
	var melee: Dictionary = field_state.get("melee",{})
	var dual_wield := bool(melee.get("dual_wield",false))
	var main := str(melee.get("main_hand",""))
	weapon_grip.disabled = main!="sword" or weapon_item_index("sword_off")<0
	weapon_grip.text = "X · 收起左手剑" if dual_wield else "X · 装备左手剑"
	weapon_grip.tooltip_text = "双剑各占一只手；盾牌与左手剑互斥。" if not weapon_grip.disabled else "先拾取两把剑，再装备主手剑。"
	var id := weapon_item_index(selected_weapon)
	if id < 0:
		selection_mark.hide()
		weapon_action.disabled = true
		_sync_stow_focus()
		weapon_action.text = "空槽"
		selected_info.text = "主手：剑 / 斧 / 矛 · 副手：盾\n1 剑 · 2 斧 · 3 矛 · 4 盾\nF 收起"
		return
	var item: Dictionary = items[id]
	selected = id
	var equipped := bool(item.get("equipped",false))
	var kind := str(item.kind)
	var grip := "双手折光器" if kind==FirearmItem.PRISM_ID else "双手脉冲器" if kind==FirearmItem.PULSE_ID else FirearmItem.GRIP if kind==FirearmItem.ID else "独立左手剑" if kind=="sword_off" else ("副手格挡" if kind=="shield" else "单手武器")
	weapon_action.disabled = false
	_sync_stow_focus()
	weapon_action.text = ("收起 %s · STOW" if equipped else "装备 %s · EQUIP") % str(item.name)
	weapon_action.tooltip_text = "收起至武器背包的连续空格。" if equipped else "替换武器会收纳原武器；空间不足则保留当前装备。"
	selection_mark.visible = not equipped and int(item.grid) >= 0
	if selection_mark.visible:
		selection_mark.position = grids[int(item.grid)].origin + Vector2(item.cell) * CELL
		selection_mark.size = Vector2(item.span) * CELL
	var note := ""
	match kind:
		FirearmItem.PRISM_ID: note = "每次耗 1 枚 · 受遮挡"
		FirearmItem.PULSE_ID: note = "每次蓄力一发 · 松开后再蓄力"
		FirearmItem.ID: note = "切换武器不补弹"
		"shield": pass
		_: note = "可搭配盾牌" if kind != "sword_off" else ""
	selected_info.text = "%s · %s\n%d × %d · %s\n\n%s\n双击 / 右键：装备 / 收起\n拖放：移动 / 装备 / 收起%s" % [str(item.name),"已装备" if equipped else "武器背包",int(item.span.x),int(item.span.y),grip,FirearmItem.PRISM_CONTROLS if kind==FirearmItem.PRISM_ID else FirearmItem.PULSE_CONTROLS if kind==FirearmItem.PULSE_ID else FirearmItem.CONTROLS if kind==FirearmItem.ID else ("右键格挡" if kind=="shield" else "左键连击 · 右键格挡"),("\n" + note if not note.is_empty() else "")]

func _weapon_icon(kind: String, rect: Rect2, parent: Control = null) -> Control:
	var art := Control.new()
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_meta("weapon_kind",kind)
	art.draw.connect(func(): _draw_weapon_icon(art,str(art.get_meta("weapon_kind",""))))
	if parent != null: parent.add_child(art)
	return art

func weapon_item_art(item: Dictionary, rect: Rect2, parent: Control = null) -> Control:
	var art := Control.new()
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func():
		art.draw_style_box(style(Color(0.08,0.17,0.19,0.9),Color("78a4ab"),2),Rect2(Vector2(3,3),art.size-Vector2(6,6))))
	var icon := _weapon_icon(str(item.kind),Rect2(Vector2(7,10),art.size-Vector2(14,40)),art)
	icon.name = "WeaponIcon_" + str(item.kind)
	var text_rect := Rect2(4,art.size.y-27,art.size.x-8,22)
	var short_name := {FirearmItem.ID:FirearmItem.SHORT_NAME,FirearmItem.PULSE_ID:"脉冲器",FirearmItem.PRISM_ID:FirearmItem.PRISM_NAME,"sword":"长剑", "axe":"战斧", "spear":"长矛", "shield":"盾牌"}
	var title := label(str(short_name.get(item.kind,item.name)),text_rect,15,Color("c9e9e4"),true,art)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = text_rect.size
	if parent != null: parent.add_child(art)
	return art

func _draw_weapon_icon(art: Control, kind: String) -> void:
	# Original vector silhouettes, never atlas crops. Long hafts and asymmetric
	# axe / shield profiles remain recognizable even at inventory scale.
	if kind.is_empty(): return
	if kind=="sword_off":kind="sword"
	var source := Rect2(0,0,100,180)
	if kind == "sword": source = Rect2(25,0,50,180)
	elif kind == "spear": source = Rect2(35,0,30,180)
	var factor := minf(art.size.x/source.size.x,art.size.y/source.size.y)
	art.draw_set_transform((art.size-source.size*factor)*0.5-source.position*factor,0.0,Vector2.ONE*factor)
	var metal := Color("88a7ad")
	var edge := Color("d2e5e5")
	var dark := Color("263e49")
	var glow := Color("72eee1")
	match kind:
		FirearmItem.PRISM_ID:
			art.draw_rect(Rect2(41,71,18,80),metal)
			for i in range(-2,3):
				art.draw_line(Vector2(50,74),Vector2(50+float(i)*17,22+absf(i)*7),Color("#d5a5ff"),8,true)
			art.draw_rect(Rect2(54,113,15,19),dark)
		FirearmItem.PULSE_ID:
			art.draw_rect(Rect2(38,38,24,114),metal)
			for x in [25,64]:
				art.draw_rect(Rect2(x,12,11,62),edge)
				art.draw_line(Vector2(x+5,17),Vector2(x+5,63),glow,3,true)
			art.draw_rect(Rect2(60,85,17,22),dark)
		"rifle":
			art.draw_rect(Rect2(40,20,20,90),metal)
			art.draw_line(Vector2(50,0),Vector2(50,24),edge,6,true)
			art.draw_rect(Rect2(32,108,36,48),dark)
			art.draw_rect(Rect2(58,65,18,32),metal)
		"sword":
			_draw_armor_plate(art,[Vector2(50,5),Vector2(63,30),Vector2(59,119),Vector2(50,131),Vector2(41,119),Vector2(37,30)],metal,edge)
			art.draw_line(Vector2(50,23),Vector2(50,119),glow,3,true)
			art.draw_line(Vector2(28,133),Vector2(72,133),dark,10,true)
			art.draw_line(Vector2(29,130),Vector2(71,130),glow,3,true)
			art.draw_line(Vector2(50,136),Vector2(50,166),dark,12,true)
			for y in [143,151,159]: art.draw_line(Vector2(45,y),Vector2(55,y),metal,2,true)
			art.draw_circle(Vector2(50,172),7,metal)
		"axe":
			art.draw_line(Vector2(48,15),Vector2(48,170),dark,11,true)
			art.draw_line(Vector2(45,25),Vector2(45,129),metal,3,true)
			_draw_armor_plate(art,[Vector2(49,25),Vector2(80,16),Vector2(94,24),Vector2(88,73),Vector2(69,86),Vector2(48,65)],metal,edge)
			_draw_armor_plate(art,[Vector2(41,33),Vector2(20,36),Vector2(10,57),Vector2(40,63)],dark,edge)
			art.draw_polyline(PackedVector2Array([Vector2(90,26),Vector2(83,69),Vector2(69,79)]),glow,4,true)
			for y in [139,147,155,163]: art.draw_line(Vector2(42,y),Vector2(54,y),metal,2,true)
		"spear":
			art.draw_line(Vector2(50,45),Vector2(50,174),dark,8,true)
			art.draw_line(Vector2(48,55),Vector2(48,173),metal,2,true)
			_draw_armor_plate(art,[Vector2(50,3),Vector2(61,32),Vector2(55,50),Vector2(45,50),Vector2(39,32)],metal,edge)
			art.draw_line(Vector2(50,12),Vector2(50,40),glow,3,true)
			art.draw_line(Vector2(43,54),Vector2(57,54),glow,3,true)
			for y in [98,104,110,116,122]: art.draw_line(Vector2(45,y),Vector2(55,y),metal,2,true)
		"shield":
			_draw_armor_plate(art,[Vector2(50,20),Vector2(88,36),Vector2(91,97),Vector2(73,136),Vector2(50,159),Vector2(27,136),Vector2(9,97),Vector2(12,36)],dark,edge)
			_draw_armor_plate(art,[Vector2(50,30),Vector2(78,43),Vector2(80,95),Vector2(66,126),Vector2(50,145),Vector2(34,126),Vector2(20,95),Vector2(22,43)],metal,glow)
			art.draw_line(Vector2(50,43),Vector2(50,133),dark,8,true)
			art.draw_line(Vector2(31,76),Vector2(69,76),dark,7,true)
			art.draw_circle(Vector2(50,77),10,glow)
