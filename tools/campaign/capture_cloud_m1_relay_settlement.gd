extends "res://tests/test_normal_sortie.gd"
## Same live M1 sortie, bounded action windows; 15 sampled images/sec of 30 Hz process.
const COLLECT := [[Vector3(17.7,0,34), "supply_a"],[Vector3(17.2,0,31), "battery"],[Vector3(17.8,0,27.7), "supply_b"]]
var rendered:=false
var trace:Array[Dictionary]=[]
var counts:Dictionary={}
var adapter:=""
var sortie_id:=""

func hold_fraction() -> float:
	return float(mission.get_ui_state().get("interaction_progress",0.0))

func take(phase: String, index: int) -> void:
	var state:Dictionary=mission.get_ui_state()
	var label:="%s-%03d" % [phase,index]
	var sample:={"phase":phase,"i":index,"f":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),
		"console":state.interaction_id,"hold":state.interaction_progress,"step":state.step,
		"cargo":state.supplies,"battery":state.battery,"powered":mission.powered,
		"e":keys.get(KEY_E,false),"extraction":mission.extraction,"completed":mission.completed,
		"hud":str(mission.get_node("HUD").get("_menu")),"outcome":campaign.get("receipt").get("outcome","")}
	trace.append(sample)
	counts[phase]=int(counts.get(phase,0))+1
	if rendered:
		RenderingServer.force_draw()
		var im:=root.get_texture().get_image()
		check(im!=null and im.get_size()==Vector2i(1280,720) and im.save_png(output.get_base_dir().path_join(label+".png"))==OK,
			"original Godot image for "+label)

func clip(phase: String, n: int, release_at := -1) -> void:
	for i in n:
		if i==release_at: push_key(KEY_E,false)
		await frames(2)
		take(phase,i)

func finish() -> void:
	for k:Key in keys.keys():push_key(k,false)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null: quit(2); return
	f.store_string(JSON.stringify({"mode":"m1_relay_extract","fps":15,"process_hz":30,"rendered":rendered,
		"adapter":adapter,"sortie":sortie_id,"trace":trace,"counts":counts,"profile":snapshot(),
		"failures":failures,"steps":evidence,"method":"actual normal M1 game and UI; synthetic keyboard/mouse; forced draw only at clip samples"}, "  "))
	f.close()
	print("ARC_M1_FLOW|",JSON.stringify(counts),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	adapter=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal ARC menu"):finish();return
	RenderingServer.render_loop_enabled=false
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(campaign!=null and snapshot().get("receipts",[]).is_empty() and snapshot().get("active",{}).is_empty(),"fresh profile"):
		finish();return
	if not await deploy():finish();return
	sortie_id=str(snapshot().get("active",{}).get("id",""))
	if not check(not sortie_id.is_empty(),"real persisted sortie ID"):finish();return
	for step:Array in COLLECT:
		if not await move_to(step[0],step[1]) or not await interact(step[1]):finish();return
	if not await move_to(Vector3(21.4,0,19.5),"supply console"):finish();return
	var st:Dictionary=mission.get_ui_state()
	if not check(st.interaction_id=="console" and st.interaction_ready and st.supplies==2 and st.battery,
		"actual console ready with supplies and battery",{"prompt":st.interaction_id,"supplies":st.supplies,"battery":st.battery}):finish();return
	push_key(KEY_E,true)
	for i in 90:
		if hold_fraction()>=0.37:break
		await frames()
	await clip("cancel",10,4)
	if not check(hold_fraction()==0.0 and not mission.powered and mission.get_ui_state().interaction_ready,
		"release cleared partial hold without powering; same console available"):finish();return
	push_key(KEY_E,true)
	await frames(2)
	if not check(hold_fraction()>0 and hold_fraction()<0.12,"fresh hold restarts from zero",{"value":hold_fraction()}):finish();return
	for i in 100:
		if hold_fraction()>=0.75 or mission.powered:break
		await frames()
	await clip("power",12)
	push_key(KEY_E,false)
	if not check(mission.powered and not mission.completed and mission.get_ui_state().step==2 and snapshot().get("receipts",[]).is_empty(),
		"console starts beacon and changes objective, no early settlement"):finish();return
	if not await move_to(mission.EXIT_CENTER,"extraction",0.65):finish();return
	for i in 300:
		if mission.extraction>=0.88 or mission.completed:break
		await frames()
	if not check(not mission.completed and mission.extraction>=0.88,"normal grounded stay enters final countdown"):
		finish();return
	await clip("extract",16)
	if not check(mission.completed and mission.extraction>=1 and paused and str(mission.get_node("HUD").get("_menu"))=="settlement",
		"normal grounded extraction opens actual settlement"):finish();return
	if not check_profile("extracted",1):finish();return
	if not await return_after_settlement():finish();return
	check(snapshot().get("receipts",[]).size()==1 and snapshot().get("active",{}).is_empty(),
		"returned normally, one receipt")
	finish()
