extends "res://tests/test_normal_sortie.gd"

func run() -> void:
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "fresh process opens normal front menu"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	check_profile("extracted", 1)
	var menu := current_scene
	check(menu.status_label.text.contains("成功撤离") and menu.entries.any(func(e): return e.get("mission_id")=="pine_relay"),
		"fresh menu shows saved extraction and unlocked M2")
	finish()
