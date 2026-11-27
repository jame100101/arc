extends RefCounted
## Deliberately opt-in: a file merely existing does not make an unverified map playable.
const MAPS := [
 {"id":"training", "title":"训练场", "description":"练习移动、攀越、战斗与撤离。", "scene":"res://scenes/field_run.tscn", "enabled":true},
 {"id":"pine_forest", "mission_id":"pine_recovery", "title":"松林溪谷 · 测试版", "menu_title":"松林溪谷", "description":"沿溪谷回收物资与电池，启动撤离点。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true},
]
const RELAY := {"id":"pine_relay", "mission_id":"pine_relay", "preview_id":"pine_forest", "title":"松林溪谷 · 中继记录", "menu_title":"中继记录", "description":"启动北侧中继，取回记录后从南营撤离。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true}
const SURVEY := {"id":"pine_survey", "mission_id":"pine_survey", "preview_id":"pine_forest", "title":"松林溪谷 · 双点观测", "menu_title":"双点观测", "description":"记录东坡两个观测点，从北侧撤离。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true}
const DEPOT := {"id":"depot_yard", "mission_id":"depot_dispatch", "title":"货运转运站 · 恢复调度", "menu_title":"恢复调度", "description":"为闸门送电，传送调度清单，从北口撤离。", "scene":"res://scenes/maps/depot_yard.tscn", "enabled":true}
const FLOODWAY := {"id":"floodway", "mission_id":"floodway_transit", "title":"泄洪渠 · 穿越测线", "menu_title":"穿越测线", "description":"走西侧高桥，或等退水走东侧低桥；从北岸撤离。", "scene":"res://scenes/maps/floodway.tscn", "enabled":true}
const RIDGE := {"id":"ridge_outpost", "mission_id":"ridge_relay_defense", "title":"山脊中继站 · 守线", "menu_title":"山脊守线", "description":"守到中继传输完成，带记录从北侧撤离。", "scene":"res://scenes/maps/ridge_outpost.tscn", "enabled":true}
const RIDGE_SIDE := {"id":"ridge_signal_cache", "mission_id":"ridge_signal_cache", "preview_id":"ridge_outpost", "title":"山脊中继站 · 干扰源回收（支线）", "menu_title":"干扰源回收 · 支线", "description":"关闭干扰装置，下载档案，从北侧撤离。", "scene":"res://scenes/maps/ridge_outpost.tscn", "enabled":true}
static func maps(unlocked: Array = []) -> Array:
 var entries := MAPS.duplicate(true)
 if RELAY.mission_id in unlocked:
  entries.append(RELAY.duplicate(true))
 if SURVEY.mission_id in unlocked:
  entries.append(SURVEY.duplicate(true))
 if DEPOT.mission_id in unlocked:
  entries.append(DEPOT.duplicate(true))
 if FLOODWAY.mission_id in unlocked:
  entries.append(FLOODWAY.duplicate(true))
 if RIDGE.mission_id in unlocked:
  entries.append(RIDGE.duplicate(true))
 if RIDGE_SIDE.mission_id in unlocked:
  entries.append(RIDGE_SIDE.duplicate(true))
 return entries
