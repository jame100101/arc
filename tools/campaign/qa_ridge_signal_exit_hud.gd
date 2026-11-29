extends "res://tests/test_ridge_signal_input.gd"
## Standalone optional-contract check; never changes mission state or input timing.
var old_copy := OS.get_environment("ARC_SIGNAL_HUD_BASELINE") == "1"

func _run_sample(test_negative: bool) -> bool:
	if not await super._run_sample(test_negative): return false
	var hud := mission.get_node("HUD")
	var state: Dictionary = hud.get("_state")
	var toast := str(hud.get("_toast")) if float(hud.get("_toast_remaining")) > 0.0 else ""
	var detail := str(state.get("objective_detail", ""))
	var active := str(state.get("objective_zh", ""))
	var live := toast if not toast.is_empty() and not bool(state.get("objective_detail_priority", false)) else detail
	var green := ((mission.get_node("RelayBeacon/Lens") as MeshInstance3D).material_override as StandardMaterial3D).emission.to_html()
	var location := {"main":active,"detail":live,"toast":toast,"beacon":green,"position":str(player.global_position),"camera":str(root.get_camera_3d().global_transform) if root.get_camera_3d() != null else ""}
	if not check(active == "样本已下载，前往北侧撤离点"
		and live == ("样本已下载 · 从北侧撤离" if old_copy else "在北侧撤离点停留三秒")
		and bool(state.get("side_sampled")) and not bool(state.get("completed"))
		and not paused and int(mission.defense.wave) == 0, "side HUD after normal scanner and before payout", location):
		return false
	return await _capture("03-signal-sampled.png")
