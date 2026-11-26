extends "res://tests/test_normal_sortie.gd"
const Route=preload("res://tests/pine_survey_route.gd")
const CAP_SIZE:=Vector2i(1280,800)
var rendered:=false
var adapter:=""
var counts:Dictionary={}
var trace:Array[Dictionary]=[]
var first:Dictionary={}
var sortie:=""

func bar_rect(hud:Node,camera:Camera3D,st:Dictionary) -> Array:
	if st.interaction_kind!="survey" or not st.interaction_ready or st.interaction_progress<=0 or camera.is_position_behind(st.target_world):return []
	var scale:float=hud.get("_draw_scale")
	var origin:Vector2=hud.get("_draw_origin")
	if scale<=0:return []
	var p:Vector2=(camera.unproject_position(st.target_world)-origin)/scale
	p.x=clampf(p.x,40,1280-hud.FIELD_PROMPT_SIZE.x-30)
	p.y=clampf(p.y,110,610)
	p=hud._safe_prompt_position(p)
	p.x=minf(p.x,1044.0)
	p=hud._safe_prompt_position(p,Vector2(190,42),Vector2(8,-20))
	p=(p+Vector2(14,4))*scale+origin
	return [p.x,p.y,96*scale,2*scale]

func still(window:String) -> void:
	var i:=int(counts.get(window,0))
	counts[window]=i+1
	var st:Dictionary=mission.get_ui_state()
	var hud:Node=mission.get_node("HUD")
	var cam:=root.get_camera_3d()
	var markers:=Array(mission.survey_minimap_markers()).map(func(x):return x.id)
	var id:="%s-%03d" % [window,i]
	if rendered:
		RenderingServer.force_draw()
		var im:=root.get_texture().get_image()
		check(im!=null and im.get_size()==CAP_SIZE and im.save_png(output.get_base_dir().path_join(id+".png"))==OK,"original 1280x800 screen "+id)
	trace.append({"window":window,"i":i,"frame":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),"progress":st.interaction_progress,
		"count":st.survey_count,"focus":Input.is_action_pressed("aim"),"hud":str(hud.get("_menu")),"target":st.target_label,
		"marker_ids":markers,"point":st.interaction_id,"release":st.interaction_requires_release,"objective":st.objective_zh,
		"bar_px":bar_rect(hud,cam,st),"extraction":st.extraction,"completed":st.completed})

func observe(anchor:Vector3,desired:Array,interrupts:bool) -> bool:
	var ground:Dictionary=mission.stage.sample_ground(anchor)
	if not check(not ground.is_empty(),"actual station ground"):return false
	var point:Vector3=ground.position+Vector3.UP*1.10
	await Route.aim_at(self,point,12)
	if interrupts:
		_mouse_edge(MOUSE_BUTTON_RIGHT,true)
		for i in 90:
			if Route.progress(self)>=0.31:break
			await Route.aim_at(self,point,1)
		if not check(Route.progress(self)>=0.31 and Route.progress(self)<0.55,"partial focus before release",{"value":Route.progress(self)}):return false
		for i in 8:
			if i==3:_mouse_edge(MOUSE_BUTTON_RIGHT,false)
			await frames(2)
			still("release")
		if not check(Route.progress(self)==0.0 and mission.get_ui_state().survey_count==0,"released visual dwell to zero with no record"):return false
		if not Route.pending(self,[],"no durable objective or reward on release"):return false
	_mouse_edge(MOUSE_BUTTON_RIGHT,true)
	for i in 140:
		if Route.progress(self)>=0.84:break
		await Route.aim_at(self,point,1)
	if not check(Route.progress(self)>=0.84 and mission.get_ui_state().survey_count==desired.size()-1,"capture starts just before station commit"):return false
	var name:="south" if interrupts else "north"
	for i in 11:
		await frames(2)
		still(name)
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	await ticks(4)
	return Route.pending(self,desired,"actual right-button focus commits "+str(desired.back()))

func finish() -> void:
	for k:Key in keys.keys():push_key(k,false)
	var dst:=FileAccess.open(output,FileAccess.WRITE)
	if dst==null:quit(2);return
	dst.store_string(JSON.stringify({"rendered":rendered,"adapter":adapter,"counts":counts,"trace":trace,"sortie":sortie,
		"profile":snapshot(),"failures":failures,"steps":evidence,
		"method":"actual M3 game; normal WASD/RMB; supported camera-look seam; no teleport/forced progression"}, "  "))
	dst.close()
	print("ARC_M3_CAPTURE|",JSON.stringify(counts),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	adapter=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=CAP_SIZE
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal startup"):finish();return
	RenderingServer.render_loop_enabled=false
	campaign=root.get_node_or_null("ArcCampaign")
	first=snapshot()
	if not await Route.deploy_survey(self):finish();return
	sortie=str(snapshot().get("active",{}).get("id",""))
	if not check(sortie=="sortie-3" and first.get("character_id")=="human","authentic third sortie from M2 save"):finish();return
	if not await Route.drive_survey(self,observe):finish();return
	await frames(4)
	still("settlement")
	if not Route.survey_receipt(self,"one genuine M3 report with old rewards untouched") or not await return_after_settlement():finish();return
	var last:=snapshot()
	check(last.get("receipts",{}).get("sortie-1")==first.get("receipts",{}).get("sortie-1")
		and last.get("receipts",{}).get("sortie-2")==first.get("receipts",{}).get("sortie-2")
		and "depot_dispatch" in last.get("unlocked_missions",[]),"prior receipts unchanged; depot unlock")
	finish()
