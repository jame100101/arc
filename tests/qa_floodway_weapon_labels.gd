extends "res://tests/test_campaign_main_six.gd"
## Only the three confirmed Floodway billboards, not the shared HUD or shield.
const EXPECT := {"weapon_sword":"裂光剑", "weapon_axe":"断层斧", "weapon_spear":"脉冲长矛"}
var height := 720
var visual := false
var commits := 0
var tags: Array[Label3D] = []

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--height="): height = int(arg.trim_prefix("--height="))
	root.size = Vector2i(1280,height)
	visual = DisplayServer.get_name() != "headless"
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU),"normal front menu"):
		finish(); return
	campaign = root.get_node("ArcCampaign")
	if not await FinalRoutes._deploy(self):
		finish(); return
	await _exercise()
	finish()

func _exercise() -> void:
	var old_profile := snapshot()
	var axe: Dictionary = {}
	for item: Dictionary in mission.melee.targets:
		if item.id == "weapon_axe": axe = item
		var children: Array[Node] = item.body.find_children("*","Label3D",false,false)
		if item.id == "weapon_shield":
			if not check(children.is_empty(),"shield stays unchanged"): return
			continue
		if not EXPECT.has(item.id): continue
		if not check(children.size() == (0 if mode == "candidate" else 1),"one expected label leg: "+str(item.id)): return
		if mode != "candidate":
			var tag := children[0] as Label3D
			if not check(tag.text.begins_with(EXPECT[item.id]+"\nE · "),"exact clipped item signature: "+tag.text): return
			tags.append(tag)
	# The same default spawn and ordinary west strafe as the original recorded M5 entrance.
	var from := player.global_position
	push_key(KEY_A,true)
	await frames(30)
	push_key(KEY_A,false)
	if not check(player.global_position.x < from.x-2.0,"ordinary west strafe across staging gear"): return
	paused = true
	await _picture("west")
	if mode != "candidate":
		for tag in tags: tag.hide()
		await _picture("toggle")
		for tag in tags: tag.show()
	paused = false
	await ticks(12)
	if not await move_to(Vector3(-3.37,0,14.45),"south of axe",0.21) or not await move_to(Vector3(-3.37,0,13.59),"planted facing axe",0.18): return
	await ticks(18)
	var state: Dictionary = mission.get_ui_state()
	if not check(state.get("interaction_id") == "weapon_axe" and state.get("interaction_ready") and state.get("interaction_tap"),"actual axe HUD tap still available",{"state":state.get("interaction_id"),"ready":state.get("interaction_ready"),"pos":str(player.global_position)}): return
	await _picture("near")
	mission.interaction_committed.connect(_on_pickup)
	# Against the diagnostic hidden-label leg or the actual candidate.
	for tag in tags: tag.hide()
	await tap_key(KEY_E)
	await ticks(98)
	var bag: Array = mission.melee.items
	check(commits == 1 and axe.taken and not axe.body.visible and snapshot() == old_profile and bag.filter(func(row): return row.get("id") == "axe").size() == 1,
		"one ordinary E tap picks up one axe without save/reward changes",{"commits":commits,"bag":bag})
	await _picture("after")

func _on_pickup(id: String) -> void:
	if id == "weapon_axe": commits += 1

func _picture(name: String) -> void:
	if not visual: return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and image.get_size() == Vector2i(1280,height):
		check(image.save_png(output+"-"+name+".png") == OK,"recorded exact rendered "+name)
	else:
		check(false,"failed render receipt "+name)
