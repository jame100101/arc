extends RefCounted
## Stable identity for the current implemented firearm. A definition by itself
## does not register gameplay, inventory ownership, or an input binding.
const ID := "rifle"
const NAME := "训练步枪"
const SPAN := Vector2i(2, 4)
const SHORT_NAME := "步枪"
const HOTKEY := KEY_5
const SLOT := "5"
const GRIP := "双手步枪"
const CONTROLS := "左键射击 · 右键瞄准 · R 换弹"
const INVENTORY_NOTE := CONTROLS + "；弹药不随装备切换补充。"

const PULSE_ID := "pulse_projector"
const PULSE_NAME := "晨星脉冲器"
const PULSE_SPAN := Vector2i(2, 3)
const PULSE_CONTROLS := "按住左键蓄力 · 右键瞄准 · R 装填"
const PULSE_CAPACITY := 5
const PULSE_RESERVE := 15
const PULSE_RELOAD := 2.35
const PULSE_CHARGE := 0.85

const PRISM_ID := "prism_fan"
const PRISM_NAME := "折光扇"
const PRISM_SPAN := Vector2i(2, 2)
const PRISM_CONTROLS := "左键单次折光 · 右键瞄准 · R 装填"
const PRISM_CAPACITY := 3
const PRISM_RESERVE := 9
const PRISM_RELOAD := 1.75
const ITEM_IDS := [ID, PULSE_ID, PRISM_ID]

static func supports(id: String) -> bool:
	return id in ITEM_IDS

static func item_name(id: String) -> String:
	match id:
		PULSE_ID: return PULSE_NAME
		PRISM_ID: return PRISM_NAME
	return NAME

static func item_span(id: String) -> Vector2i:
	match id:
		PULSE_ID: return PULSE_SPAN
		PRISM_ID: return PRISM_SPAN
	return SPAN
