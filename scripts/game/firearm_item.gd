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
