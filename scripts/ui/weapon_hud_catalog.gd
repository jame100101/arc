extends RefCounted
## Display-only registry. Adding an icon does not create inventory, ammunition,
## equipment, input bindings, or a weapon. The live gameplay authority owns those.
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
const DEFAULTS := {
	FirearmItem.PRISM_ID:{"label":FirearmItem.PRISM_NAME,"icon":FirearmItem.PRISM_ID,"slot":""},
	FirearmItem.ID:{"label":FirearmItem.NAME,"icon":"rifle","slot":FirearmItem.SLOT},
	FirearmItem.PULSE_ID:{"label":FirearmItem.PULSE_NAME,"icon":FirearmItem.PULSE_ID,"slot":""},
	"sword":{"label":"裂光剑","icon":"sword","slot":"1"},
	"axe":{"label":"断层斧","icon":"axe","slot":"2"},
	"spear":{"label":"脉冲长矛","icon":"spear","slot":"3"},
	"shield":{"label":"棱面盾","icon":"shield","slot":"4"},
	"unarmed":{"label":"空手","icon":"unarmed","slot":""}}
const SHAPES := {
	FirearmItem.PRISM_ID:[[Vector2(18,18),Vector2(82,18),Vector2(112,2),Vector2(121,5),Vector2(109,17),Vector2(128,11),Vector2(132,19),Vector2(118,24),Vector2(132,28),Vector2(127,37),Vector2(106,31),Vector2(115,42),Vector2(105,46),Vector2(82,26),Vector2(58,26),Vector2(55,42),Vector2(46,42),Vector2(45,26),Vector2(18,26)]],
	FirearmItem.PULSE_ID:[[Vector2(7,18),Vector2(41,14),Vector2(86,16),Vector2(98,10),Vector2(135,11),Vector2(131,16),Vector2(101,18),Vector2(101,27),Vector2(131,29),Vector2(135,34),Vector2(97,35),Vector2(87,25),Vector2(62,26),Vector2(57,38),Vector2(48,38),Vector2(48,25),Vector2(7,25)]],
	"rifle":[[Vector2(0,9),Vector2(25,9),Vector2(35,14),Vector2(105,14),Vector2(109,16),Vector2(136,16),Vector2(136,20),Vector2(109,20),Vector2(105,24),Vector2(62,24),Vector2(66,38),Vector2(54,40),Vector2(49,24),Vector2(42,24),Vector2(39,36),Vector2(31,33),Vector2(34,24),Vector2(29,24),Vector2(24,19),Vector2(0,25)],[Vector2(43,9),Vector2(56,9),Vector2(56,4),Vector2(73,4),Vector2(73,9),Vector2(98,9),Vector2(98,12),Vector2(43,12)],[Vector2(122,10),Vector2(125,10),Vector2(125,17),Vector2(122,17)]],
	"sword":[[Vector2(5,19),Vector2(25,19),Vector2(25,8),Vector2(30,8),Vector2(34,17),Vector2(117,17),Vector2(138,22),Vector2(117,27),Vector2(34,27),Vector2(30,36),Vector2(25,36),Vector2(25,25),Vector2(5,25)]],
	"axe":[[Vector2(24,38),Vector2(74,9),Vector2(77,14),Vector2(28,43)],[Vector2(57,6),Vector2(68,7),Vector2(82,2),Vector2(105,8),Vector2(111,18),Vector2(104,30),Vector2(83,28),Vector2(76,20),Vector2(65,18)]],
	"spear":[[Vector2(4,20),Vector2(107,20),Vector2(107,17),Vector2(119,13),Vector2(139,22),Vector2(119,31),Vector2(107,27),Vector2(107,24),Vector2(4,24)]],
	"shield":[[Vector2(48,7),Vector2(70,1),Vector2(92,7),Vector2(89,27),Vector2(81,36),Vector2(70,43),Vector2(59,36),Vector2(51,27)]],
	"unarmed":[[Vector2(50,24),Vector2(49,13),Vector2(54,10),Vector2(58,15),Vector2(58,5),Vector2(64,4),Vector2(67,11),Vector2(68,3),Vector2(74,3),Vector2(77,12),Vector2(79,6),Vector2(85,7),Vector2(88,20),Vector2(92,17),Vector2(96,21),Vector2(91,30),Vector2(82,36),Vector2(82,43),Vector2(61,43),Vector2(61,34)]],
	"generic":[[Vector2(70,3),Vector2(90,22),Vector2(70,41),Vector2(50,22)]]}
var entries: Dictionary = DEFAULTS.duplicate(true)

func register_display(kind: String, definition: Dictionary) -> bool:
	if kind.is_empty() or not definition.has("label") or not SHAPES.has(str(definition.get("icon",""))):return false
	entries[kind]={"label":str(definition.label),"icon":str(definition.icon),"slot":str(definition.get("slot",""))}
	return true

func describe(kind: String) -> Dictionary:
	return entries.get(kind,{"label":kind,"icon":"generic","slot":""}).duplicate()

func resolve(melee: Dictionary, rifle_equipped: bool) -> Dictionary:
	return resolve_equipped(melee, FirearmItem.ID if rifle_equipped else "")

func resolve_equipped(melee: Dictionary, firearm_id: String) -> Dictionary:
	if not firearm_id.is_empty():
		var result:=describe(firearm_id)
		result.merge({"kind":firearm_id,"offhand":"","show_ammo":true})
		return result
	var main:=str(melee.get("main_hand",""))
	var off:=str(melee.get("off_hand",""))
	var kind:=main if not main.is_empty() else (off if not off.is_empty() else "unarmed")
	var result:=describe(kind)
	# Only real equipped IDs. An offhand is not inferred from ownership or old saves.
	result.merge({"kind":kind,"offhand":off if not main.is_empty() else "","show_ammo":false})
	return result

func draw_icon(surface: Control, icon: String, rect: Rect2, color: Color) -> void:
	var source: Array = SHAPES.get(icon,SHAPES.generic)
	# Tall shield/fist should fill their slot; long weapons retain their profile.
	var from:=Rect2(0,0,140,44)
	if icon=="shield":from=Rect2(47,0,46,44)
	elif icon=="unarmed":from=Rect2(48,2,49,42)
	var factor:=minf(rect.size.x/from.size.x,rect.size.y/from.size.y)
	var offset:=rect.get_center()-from.get_center()*factor
	for part in source:
		var polygon:=PackedVector2Array()
		for point in part:polygon.append(offset+point*factor)
		surface.draw_colored_polygon(polygon,color)
