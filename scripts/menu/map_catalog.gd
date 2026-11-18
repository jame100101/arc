extends RefCounted
## Deliberately opt-in: a file merely existing does not make an unverified map playable.
const MAPS := [
 {"id":"training", "title":"训练场", "description":"移动、攀越与战斗训练。\n搜集物资，启动撤离点。", "scene":"res://scenes/field_run.tscn", "enabled":true},
 {"id":"pine_forest", "title":"松林溪谷 · 测试版", "description":"沿溪谷搜集物资与电池，启动撤离。\n地图细节与性能仍在验证。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true},
]
static func maps() -> Array:
 return MAPS.duplicate(true)
