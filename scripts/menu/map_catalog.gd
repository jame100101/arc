extends RefCounted
## Deliberately opt-in: a file merely existing does not make an unverified map playable.
const MAPS := [
 {"id":"training", "title":"训练场", "description":"移动、攀越与战斗训练。\n搜集物资，启动撤离点。", "scene":"res://scenes/field_run.tscn", "enabled":true},
 {"id":"pine_forest", "mission_id":"pine_recovery", "title":"松林溪谷 · 测试版", "description":"沿溪谷搜集物资与电池，启动撤离。\n地图细节与性能仍在验证。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true},
]
const RELAY := {"id":"pine_relay", "mission_id":"pine_relay", "preview_id":"pine_forest", "title":"松林溪谷 · 中继记录", "description":"先启动溪谷北侧中继，再沿原路读取缓存。\n带着记录返回南侧营地撤离。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true}
const SURVEY := {"id":"pine_survey", "mission_id":"pine_survey", "preview_id":"pine_forest", "title":"松林溪谷 · 双点观测", "description":"在东坡靠近两个观测点，持续对准以记录。\n顺序不限，记录后由北侧撤离。", "scene":"res://scenes/maps/pine_forest.tscn", "enabled":true}
const DEPOT := {"id":"depot_yard", "mission_id":"depot_dispatch", "title":"货运转运站 · 恢复调度", "description":"给货场闸门送电，穿过通道传送调度清单。\n发出清单后，从北侧出口撤离。", "scene":"res://scenes/maps/depot_yard.tscn", "enabled":true}
const FLOODWAY := {"id":"floodway", "mission_id":"floodway_transit", "title":"泄洪渠 · 穿越测线", "description":"西侧高桥随时可走；东侧低桥需等退水。\n走完整条过渠路线，从北侧出口撤离。", "scene":"res://scenes/maps/floodway.tscn", "enabled":true}
const RIDGE := {"id":"ridge_outpost", "mission_id":"ridge_relay_defense", "title":"山脊中继站 · 守线", "description":"进入中继区，挡住来袭机器人，并守到传输完成。\n带着中继记录从北侧撤离。", "scene":"res://scenes/maps/ridge_outpost.tscn", "enabled":true}
const RIDGE_SIDE := {"id":"ridge_signal_cache", "mission_id":"ridge_signal_cache", "preview_id":"ridge_outpost", "title":"山脊中继站 · 干扰源回收（支线）", "description":"高风险可选行动，不影响主线通关。\n关闭干扰装置，下载记录，再从北侧撤离。", "scene":"res://scenes/maps/ridge_outpost.tscn", "enabled":true}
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
