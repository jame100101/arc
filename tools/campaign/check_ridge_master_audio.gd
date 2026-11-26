extends "res://tests/test_ridge_input.gd"
## Captures normal game audio on Godot's deterministic offline movie clock.
## Fixture selects the earned M6 mission without rewriting gameplay or sound.
var input_edges:Array[Dictionary]=[]
var sample_trace:Array[Dictionary]=[]
var old_ammo:int=-1
var old_hits:int=-1
var capture_active:=false
var origin_frame:int=-1

func _mouse_edge(button:MouseButton,pressed:bool) -> void:
	super._mouse_edge(button,pressed)
	if button==MOUSE_BUTTON_LEFT and capture_active:
		input_edges.append({"frame":Engine.get_process_frames(),"down":pressed,"physics":Engine.get_physics_frames()})

func note_ammo_events() -> void:
	while capture_active:
		await process_frame
		var weapon:Dictionary=mission.firearm.get_state()
		var ammo:int=int(weapon.get("ammo",-1))
		var hits:int=int(weapon.get("hits",-1))
		if ammo!=old_ammo or hits!=old_hits:
			sample_trace.append({"frame":Engine.get_process_frames(),"ammo":ammo,"hits":hits,"previous_ammo":old_ammo,"previous_hits":old_hits})
			old_ammo=ammo
			old_hits=hits

func run() -> void:
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"actual menu opens"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if not await _deploy() or not await _arm():finish();return
	var start:Dictionary=mission.firearm.get_state()
	if not check(int(start.get("ammo",-1))==24 and int(start.get("hits",-1))==0,"normal acquisition and equipping starts 24 rounds"):finish();return
	origin_frame=Engine.get_process_frames()
	old_ammo=24
	old_hits=0
	capture_active=true
	note_ammo_events.call_deferred()
	await frames(45)
	if not await _grounded(RELAY,"normal walk to relay with no pasted audio"):finish();return
	if not await _wave(1,2):finish();return
	await frames(45)
	var after:Dictionary=mission.firearm.get_state()
	check(int(after.get("ammo",-1))==20 and int(after.get("hits",-1))==4,"four accepted regular shots and four hits before end",after)
	finish()

func finish() -> void:
	capture_active=false
	for key:Key in keys.keys():push_key(key,false)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"trace":sample_trace,"input":input_edges,"start_frame":origin_frame,
		"fps":Engine.get_frames_per_second(),"fps_lock":Engine.max_fps,"finish_frame":Engine.get_process_frames(),
		"steps":evidence,"failures":failures},"  "))
	f.close()
	print("RIDGE_AUDIO|",sample_trace.size(),"|",failures.size())
	quit(0 if failures.is_empty() else 1)
