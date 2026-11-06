extends RefCounted
## Original prototype weapon specification, meters / seconds / health units.
const GRID := 3
const GRID_SIZE := Vector2i(10,6)
const KINDS := ["sword","axe","spear","shield"]
const DATA := {
	"sword":{"name":"裂光剑","span":Vector2i(1,4),"damage":95,"two_damage":140,"cost":22.0,"two_cost":32.0,"windup":0.24,"active":0.24,"recovery":0.30,"two_windup":0.38,"two_active":0.30,"two_recovery":0.42,"range":1.7},
	"axe":{"name":"断层斧","span":Vector2i(2,3),"damage":125,"two_damage":185,"cost":30.0,"two_cost":42.0,"windup":0.34,"active":0.24,"recovery":0.44,"two_windup":0.48,"two_active":0.30,"two_recovery":0.56,"range":1.55},
	"spear":{"name":"脉冲长矛","span":Vector2i(1,6),"damage":105,"two_damage":105,"cost":25.0,"two_cost":25.0,"windup":0.27,"active":0.24,"recovery":0.40,"two_windup":0.27,"two_active":0.24,"two_recovery":0.40,"range":2.5},
	"shield":{"name":"棱面盾","span":Vector2i(2,3),"damage":0,"cost":0.0,"range":0.0}}
