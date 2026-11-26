extends "res://tests/test_pine_relay_input.gd"
## Key excerpts from one normal M2 sortie. Seed is the genuine M1 profile.
var rendered:=false
var adapter:=""
var trace:Array[Dictionary]=[]
var counts:Dictionary={}
var first:Dictionary={}
var sortie:=""

func still(phase:String) -> void:
	var i:=int(counts.get(phase,0))
	var st:Dictionary=mission.get_ui_state()
	var hud:Node=mission.get_node("HUD")
	var bag:Control=hud.get("_inventory")
	var idx:int=bag.field_item_index(CACHE) if bag.visible else -1
	counts[phase]=i+1
	trace.append({"phase":phase,"i":i,"f":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),
		"target":st.interaction_id,"ready":st.interaction_ready,"hold":st.interaction_progress,"release":st.interaction_requires_release,
		"objective":st.objective_zh,"record":st.supplies,"powered":st.powered,"e":keys.get(KEY_E,false),
		"extract":st.extraction,"complete":st.completed,"hud":str(hud.get("_menu")),
		"inventory_index":idx,"inventory_label":str(bag.get("selected_info").text) if idx>=0 else "",
		"outcome":str(campaign.get("receipt").get("outcome",""))})
	if not rendered:return
	var label:="%s-%03d" % [phase,i]
	RenderingServer.force_draw()
	var im:=root.get_texture().get_image()
	check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(output.get_base_dir().path_join(label+".png"))==OK,
		"original mapped image "+label)

func clip(phase:String,n:int) -> void:
	for i in n:
		await frames(2)
		still(phase)

func verify_seed() -> bool:
	first=snapshot()
	return check(first.get("active",{}).is_empty() and first.get("character_id")=="human"
		and first.get("receipts",{}).size()==1 and first.get("receipts",{}).get("sortie-1",{}).get("outcome")=="extracted"
		and first.get("stash",{}).get(FIRST_REWARD,0)==1 and first.get("stash",{}).get(RECORD,0)==0,
		"genuine M1 success, no existing M2 reward, default human")

func finish() -> void:
	for k:Key in keys.keys():push_key(k,false)
	var dst:=FileAccess.open(output,FileAccess.WRITE)
	if dst==null:quit(2);return
	dst.store_string(JSON.stringify({"rendered":rendered,"adapter":adapter,"counts":counts,"trace":trace,
		"sortie":sortie,"profile":snapshot(),"failures":failures,"steps":evidence,
		"method":"actual M2 menu and M2 field on the normal Pine scene; scripted InputEvents only, no teleport or progression writes"}, "  "))
	dst.close()
	print("ARC_M2_CAPTURE|",JSON.stringify(counts),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	adapter=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal ARC menu"):finish();return
	RenderingServer.render_loop_enabled=false
	campaign=root.get_node_or_null("ArcCampaign")
	if not verify_seed() or not await deploy_relay():finish();return
	sortie=str(snapshot().get("active",{}).get("id",""))
	if not check(sortie=="sortie-2","new authentic M2 sortie ID"):finish();return
	for point in [Vector3(17.7,0,34),CACHE_APPROACH,Vector3(17.8,0,27.7)]:
		if not await move_to(point,"original north trail"):finish();return
	push_key(KEY_E,true)
	await frames(3)
	if not await move_to(RELAY_APPROACH,"actual north relay"):finish();return
	var st:Dictionary=mission.get_ui_state()
	if not check(st.interaction_id=="console" and st.interaction_ready and st.interaction_requires_release and st.interaction_progress==0.0 and not mission.powered,
		"held on approach does not start relay"):finish();return
	await clip("release_required",1)
	push_key(KEY_E,false)
	await frames(4)
	if not check(not mission.get_ui_state().interaction_requires_release,"release clears instruction"):finish();return
	push_key(KEY_E,true)
	for i in 90:
		if float(mission.get_ui_state().interaction_progress)>=0.82: break
		await frames()
	await clip("relay",8)
	push_key(KEY_E,false)
	if not expect_pending(["console"],"valid hold opens M2 cache; no payout"):finish();return
	if not await move_to(Vector3(17.8,0,27.7),"creek return") or not await move_to(CACHE_APPROACH,"M2 record cache"):finish();return
	st=mission.get_ui_state()
	if not check(st.interaction_id==CACHE and st.interaction_ready and st.interaction_tap,"record cache has real tap prompt"):finish();return
	await clip("collect",1)
	push_key(KEY_E,true)
	await clip("collect",1)
	push_key(KEY_E,false)
	await clip("collect",3)
	if not expect_pending(["console",CACHE],"no payout before extracting the actual record"):finish();return
	var inv:Control=mission.get_node("HUD").get("_inventory")
	await tap_key(KEY_TAB)
	var index:int=inv.field_item_index(CACHE)
	var item:Dictionary=inv.items[index] if index>=0 else {}
	var cell:Button=inv.find_child("Cell_%d_%d_%d" % [item.grid,item.cell.x,item.cell.y],true,false) if index>=0 else null
	if not check(paused and inv.visible and index>=0 and str(inv.get("status_line").text).contains("中继记录 1/1")
		and cell!=null and await click(cell) and str(inv.get("selected_info").text).begins_with("中继记录\n\n")
		and not str(inv.get("selected_info").text).contains("电池"),"actual backpack card and detail use the earned record, not battery or generic supplies"):
		finish();return
	await clip("backpack",1)
	await tap_key(KEY_TAB)
	if not check(not paused and player.input_enabled,"return to same field without advancing payout"):finish();return
	if not await move_to(Vector3(17.7,0,34),"camp approach") or not await move_to(CAMP,"normal camp extraction",0.65):finish();return
	for i in 280:
		if mission.extraction>=0.91 or mission.completed:break
		await frames()
	await clip("extract",12)
	if not check(mission.completed and mission.extraction>=1 and mission.get_node("HUD").get("_menu")=="settlement","real camp dwell opens settlement"):
		finish();return
	if not check_relay_receipt("unique M1/M2 rewards") or not await return_after_settlement():finish();return
	var end:=snapshot()
	check(end.get("receipts",{}).get("sortie-1")==first.get("receipts",{}).get("sortie-1")
		and "pine_survey" in end.get("unlocked_missions",[]) and not "pine_survey" in end.get("completed_missions",[]),
		"prior M1 unchanged; M3 unlocked not completed")
	finish()
