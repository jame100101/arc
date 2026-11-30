extends RefCounted
## Deliberately opt-in: a file merely existing does not make an unverified map playable.
const MAPS := [
 {"id":"training", "title":"训练场", "description":"", "scene":"res://scenes/field_run.tscn", "enabled":true},
 {"id":"pine_forest", "mission_id":"pine_recovery", "title":"松林溪谷 · 测试版", "menu_title":"松林溪谷", "description":"取物资与电池，启动撤离点", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true},
]
const RELAY := {"id":"pine_relay", "mission_id":"pine_relay", "preview_id":"pine_forest", "title":"松林溪谷 · 中继记录", "menu_title":"中继记录", "description":"开北侧中继，取记录，南营撤离", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true}
const SURVEY := {"id":"pine_survey", "mission_id":"pine_survey", "preview_id":"pine_forest", "title":"松林溪谷 · 双点观测", "menu_title":"双点观测", "description":"测东坡两点，从北侧撤离", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true}
const DEPOT := {"id":"depot_yard", "mission_id":"depot_dispatch", "title":"货运转运站 · 恢复调度", "menu_title":"恢复调度", "description":"闸门供电、传清单，北口撤离", "scene":"res://scenes/maps/depot_yard.tscn", "enabled":true}
const FLOODWAY := {"id":"floodway", "mission_id":"floodway_transit", "title":"泄洪渠 · 穿越测线", "menu_title":"穿越测线", "description":"西走高桥，东侧低桥等退水；北岸撤离", "scene":"res://scenes/maps/floodway.tscn", "enabled":true}
const RIDGE := {"id":"ridge_outpost", "mission_id":"ridge_relay_defense", "title":"山脊中继站 · 守线", "menu_title":"山脊守线", "description":"守到中继传完，从北侧撤离", "scene":"res://scenes/maps/ridge_outpost.tscn", "enabled":true}
const RIDGE_SIDE := {"id":"ridge_signal_cache", "mission_id":"ridge_signal_cache", "preview_id":"ridge_outpost", "title":"山脊中继站 · 干扰源回收（支线）", "menu_title":"干扰源回收 · 支线", "description":"关干扰源，下载档案，北侧撤离", "scene":"res://scenes/maps/ridge_outpost.tscn", "enabled":true}
static func maps(unlocked: Array = []) -> Array:
 if OS.has_feature("arc_web_preview"):
  var preview_entries: Array = [MAPS[0].duplicate(true)]
  for entry in [DEPOT, FLOODWAY]:
   if entry.mission_id in unlocked:
    preview_entries.append(entry.duplicate(true))
  return preview_entries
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
