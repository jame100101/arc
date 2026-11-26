extends "res://tests/test_normal_sortie.gd"
## Read the existing isolated profile from a fresh process. No new sortie or save.
func run() -> void:
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"menu after relaunch"):
		finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	var s:=snapshot()
	var receipts:Dictionary=s.get("receipts",{})
	var record:Dictionary=receipts.get("sortie-1",{})
	check(s.get("active",{}).is_empty() and receipts.size()==1 and record.get("mission_id","")=="pine_recovery"
		and record.get("outcome","")=="extracted" and int(record.get("rewards",{}).get("pine_recovery_token",0))==1
		and int(s.get("stash",{}).get("pine_recovery_token",0))==1 and "pine_recovery" in s.get("completed_missions",[]),
		"relaunch persisted exactly one M1 receipt and token",{"receipt":record})
	finish()
