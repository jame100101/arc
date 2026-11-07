extends RefCounted
## Original prototype weapon specification, meters / seconds / health units.
const GRID := 3
const GRID_SIZE := Vector2i(10,6)
const KINDS := ["sword","axe","spear","shield","sword_off"]
const DATA := {
	"sword":{"name":"裂光剑","span":Vector2i(1,4),"damage":95,"cost":22.0,"windup":0.26,"active":0.34,"recovery":0.62,"range":1.7},
	"sword_off":{"name":"裂光剑 · 左手","span":Vector2i(1,4),"damage":95,"cost":22.0,"windup":0.26,"active":0.34,"recovery":0.62,"range":1.7},
	"axe":{"name":"断层斧","span":Vector2i(2,3),"damage":125,"cost":30.0,"windup":0.34,"active":0.34,"recovery":0.68,"range":1.55},
	"spear":{"name":"脉冲长矛","span":Vector2i(1,6),"damage":105,"cost":25.0,"windup":0.27,"active":0.24,"recovery":0.40,"range":2.5},
	"shield":{"name":"棱面盾","span":Vector2i(2,3),"damage":0,"cost":0.0,"range":0.0}}
