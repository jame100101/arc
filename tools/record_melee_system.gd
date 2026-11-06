extends SceneTree
## Actual engine gameplay, only synthetic input. No teleport or item/stat writes.
var mission:Node3D
var pc:PlayerController
var rig:CameraRig
var inventory:Control
var m:Node3D
var movement:=Vector3.ZERO
var heading:=0.0
var count:=0
var failures:=0
var events:Array[Dictionary]=[]
var phase_title:Label
var headless:=false
var out:="res://../frames/melee"
func _initialize() -> void:
	headless=DisplayServer.get_name()=="headless";run.call_deferred()
func check(ok:bool,label:String) -> void:
	print(("PASS|" if ok else "FAIL|")+label)
	if not ok:failures+=1
func frames(n:int) -> void:
	for i in n:
		if not paused:
			var change:=wrapf(heading-rig.yaw,-PI,PI)
			Input.action_release("look_left");Input.action_release("look_right")
			if absf(change)>0.025:Input.action_press("look_left" if change>0 else "look_right",0.60 if absf(change)>0.12 else 0.36)
			for action in ["move_forward","move_back","move_left","move_right"]:Input.action_release(action)
			if movement.length()>0.01:
				var local:=Basis(Vector3.UP,-rig.yaw)*movement
				if absf(local.x)>0.02:Input.action_press("move_right" if local.x>0 else "move_left",absf(local.x))
				if absf(local.z)>0.02:Input.action_press("move_back" if local.z>0 else "move_forward",absf(local.z))
		await process_frame
		if not headless:await RenderingServer.frame_post_draw
		count+=1
func stop() -> void:
	movement=Vector3.ZERO
	for action in ["move_forward","move_back","move_left","move_right"]:Input.action_release(action)
func key(code:Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=down;Input.parse_input_event(event);await frames(2)
func shot(label:String) -> void:
	if not headless:root.get_texture().get_image().save_png(out+"/"+label+".png")
	events.append({"label":label,"frame":count,"seconds":count/30.0,"position":str(pc.global_position),"melee":m.get_state(),"health":mission.get_player_stats().health,"energy":mission.get_player_stats().energy,"target_hp":m.training_targets[0].health,"camera_yaw":rig.yaw,"facing_yaw":pc.facing_yaw})
	print("SHOT|",label,"|",pc.global_position,"|",m.phase,"|target=",m.training_targets[0].health)
func title(text:String) -> void:phase_title.text=text
func walk_to(goal:Vector3,label:String) -> void:
	for i in 420:
		var d:=goal-pc.global_position;d.y=0
		if d.length()<0.10:stop();await frames(8);return
		movement=d.normalized()*clampf(d.length()/1.25,0.60,1.0)
		await frames(1)
	stop();check(false,"Route "+label);finish()
func pickup(kind:String,goal:Vector3) -> void:
	title("FIELD PICKUP  /  "+kind.to_upper())
	await walk_to(goal,kind)
	Input.action_press("interact");await frames(43);Input.action_release("interact");await frames(10)
	check(m._find(kind)>=0,"Real E pickup "+kind);shot("pickup_"+kind)
func armor_pickup(slot:String,goal:Vector3) -> void:
	title("ARMOR FIT / "+slot.to_upper())
	await walk_to(goal,"armor "+slot)
	Input.action_press("interact");await frames(43);Input.action_release("interact");await frames(8)
	check(mission.armor.equipment[slot].equipped,"Real armor pickup "+slot)
func attack(label:String,delay:int) -> void:
	title(label)
	var before:int=m.hit_count
	Input.action_press("melee_attack");await frames(2);Input.action_release("melee_attack")
	await frames(delay);shot(label.to_lower().replace(" / ","_").replace(" ","_"))
	await frames(52)
	check(m.hit_count==before+1,"One actual swept hit "+label)
func guard(label:String) -> void:
	title(label);Input.action_press("aim");await frames(22);shot(label.to_lower().replace(" / ","_").replace(" ","_"));await frames(18);Input.action_release("aim");await frames(8)
func click(control:Control) -> void:
	var p:=control.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;Input.parse_input_event(e);await frames(4)
func finish() -> void:
	stop();Input.action_release("aim");Input.action_release("interact");Input.action_release("melee_attack")
	var data:={"input":"synthetic mouse, keyboard and action events","rendering":"Godot 4.6.3 GL Compatibility / Mesa llvmpipe software render; fixed 30fps offline capture, not real-time performance","teleports":0,"inventory_or_vitals_writes":0,"failures":failures,"frames":count,"events":events}
	var f:=FileAccess.open(out+("/preflight.json" if headless else "/recording-events.json"),FileAccess.WRITE);f.store_string(JSON.stringify(data,"\t"))
	print("RECORDING_RESULT|failures=",failures,"|frames=",count);quit(1 if failures else 0)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(out);root.size=Vector2i(1280,720)
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	pc=mission.player;rig=pc.get_node("CameraRig");m=mission.melee;inventory=mission.get_node("HUD")._inventory
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var overlay:=CanvasLayer.new();overlay.layer=30;overlay.scale=Vector2(0.8,0.8);root.add_child(overlay)
	phase_title=Label.new();phase_title.position=Vector2(470,42);phase_title.add_theme_font_size_override("font_size",25);phase_title.modulate=Color("d6e3e3");overlay.add_child(phase_title)
	var badge:=Label.new();badge.text="GODOT 4.6.3  |  SCRIPTED INPUT  |  SOFTWARE RENDER  |  NO TELEPORTS";badge.position=Vector2(700,875);badge.add_theme_font_size_override("font_size",13);badge.modulate=Color(0.9,0.9,0.9,0.7);overlay.add_child(badge)
	heading=PI;title("MELEE SYSTEM  /  LIVE GAMEPLAY")
	await frames(70);shot("00_spawn")
	await armor_pickup("chest",Vector3(2.7,0,10.3))
	await armor_pickup("helmet",Vector3(5.8,0,13.35))
	await armor_pickup("shoulder_l",Vector3(8.5,0,13.35))
	await armor_pickup("shoulder_r",Vector3(11.2,0,13.35))
	await armor_pickup("belt",Vector3(11.2,0,9.35))
	await armor_pickup("glove_r",Vector3(8.5,0,9.35))
	await armor_pickup("glove_l",Vector3(5.8,0,9.35))
	await armor_pickup("legs",Vector3(-5.5,0,13.35))
	await armor_pickup("boots",Vector3(-8.5,0,13.35))
	check(mission.armor.get_state().equipped_count==9,"All nine original armor pieces remain functional")
	shot("00_full_armor_fit")
	await pickup("sword",Vector3(-2,0,14.1))
	await pickup("axe",Vector3(-5.1,0,14.1))
	await pickup("spear",Vector3(-8.2,0,14.1))
	await pickup("shield",Vector3(-11.3,0,14.1))
	title("LIVE INVENTORY  /  FOUR WEAPON FOOTPRINTS")
	await key(KEY_F);await key(KEY_TAB);await frames(32);shot("05_real_weapon_inventory")
	check(inventory.visible and m.items.size()==4 and m.main_hand=="","All four stowed in actual grid")
	await frames(25);await key(KEY_TAB);await frames(8);await key(KEY_1)
	title("APPROACH TRAINING TARGET")
	await walk_to(Vector3(-11.3,0,13.8),"clear line")
	await walk_to(Vector3(3.2,0,13.9),"strike target")
	heading=PI;Input.action_press("aim");await frames(20);Input.action_release("aim");await frames(12)
	await attack("SWORD / ONE HAND",9)
	await guard("SWORD / ONE HAND GUARD")
	await key(KEY_X);check(m.two_handed,"Key X switches sword grip");await frames(18)
	await attack("SWORD / TWO HANDS",14)
	await guard("SWORD / TWO HAND GUARD")
	await key(KEY_2);await frames(18)
	await attack("AXE / ONE HAND",12)
	await guard("AXE / ONE HAND GUARD")
	await key(KEY_X);await frames(18)
	await attack("AXE / TWO HANDS",18)
	await guard("AXE / TWO HAND GUARD")
	# Target may need its visible four-second recovery after cumulative hits.
	title("TRAINING TARGET / AUTOMATIC RESET");await frames(130)
	await key(KEY_3);await frames(18)
	await attack("SPEAR / ONE HAND THRUST",11)
	await key(KEY_X);check(not m.two_handed,"Spear two-hand switch refused")
	await guard("SPEAR / ONE HAND GUARD")
	await key(KEY_4);await frames(20);await guard("SPEAR AND SHIELD / GUARD")
	title("GUARD RIG / DIRECTIONAL DAMAGE TEST")
	await walk_to(Vector3(7.5,0,13.65),"guard rig")
	Input.action_press("aim");await frames(15);await key(KEY_T)
	var health:int=mission.get_player_stats().health;var blocks:int=m.blocked_count
	await frames(75);shot("15_shield_absorbs_live_strike")
	check(m.blocked_count>blocks and mission.get_player_stats().health==health,"Training rig strike actually shield-blocked")
	Input.action_release("aim");await frames(75);shot("16_unguarded_strike_loses_health")
	check(mission.get_player_stats().health<health,"Training rig unguarded strike changes live HP")
	await key(KEY_T);await key(KEY_F);title("SAFE STOW / ORIGINAL MOVEMENT RETAINED")
	await key(KEY_V);await frames(32);shot("17_stowed_movement")
	await key(KEY_TAB);await frames(24);shot("18_final_inventory")
	check(m.items.size()==4 and m.main_hand=="" and m.off_hand=="","No item loss or duplicates")
	await frames(40);finish()
