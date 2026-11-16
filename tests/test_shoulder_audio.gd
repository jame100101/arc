extends SceneTree
var mission:Node3D
var pc:PlayerController
var gun:Node3D
var rig:CameraRig
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
	if ok:passed+=1
	else:failed+=1
	print(("PASS|" if ok else "FAIL|")+label)
func ticks(n:int):
	for i in n:await physics_frame;await process_frame
func key(k:Key,echo:bool=false):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=true;e.echo=echo;Input.parse_input_event(e)
	await ticks(1);e=e.duplicate();e.pressed=false;e.echo=false;Input.parse_input_event(e);await ticks(1)
func run():
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	pc=mission.player;gun=mission.firearm;rig=pc.get_node("CameraRig")
	await ticks(30)
	check(rig.shoulder_side==1.0,"Default right shoulder")
	check(not is_instance_valid(gun.shot_audio),"Silent until first valid shot")
	await key(KEY_5);await ticks(30)
	check(gun.equipped and rig.firearm_equipped,"Rifle framing enabled only on equip")
	Input.action_press("aim");await ticks(120)
	check(absf(rig.get_camera().fov-52)<0.1,"Rifle aim FOV settles to 52 degrees")
	check(rig._cur_dist<1.85,"Rifle aim closes boom to shoulder framing")
	var before:=rig.get_camera().global_position
	await key(KEY_Q)
	check(rig.shoulder_side==-1.0 and rig._shoulder_blend>-0.99,"Q switches smoothly not teleport")
	await ticks(90)
	check(rig._shoulder_blend<-.99,"Left shoulder completes")
	var yaw:=rig.yaw;var pitch:=rig.pitch
	await key(KEY_Q,true);check(rig.shoulder_side==-1,"Key echo does not toggle shoulder")
	await key(KEY_Q);await ticks(90)
	check(rig._shoulder_blend>.99,"Right shoulder restored")
	check(is_equal_approx(yaw,rig.yaw) and is_equal_approx(pitch,rig.pitch),"Switch preserves camera aim direction")
	check(gun.request_fire(),"Real accepted shot")
	check(gun.audio_shots_played==gun.shots_fired and gun.shot_audio.playing,"One playback per accepted shot")
	var n:int=gun.audio_shots_played
	check(not gun.request_fire() and gun.audio_shots_played==n,"Cadence refusal has no sound")
	await ticks(11);gun.ammo=0
	check(not gun.request_fire() and gun.audio_shots_played==n,"Empty refusal has no sound")
	gun.ammo=24
	for i in 12:
		await ticks(10);gun.request_fire()
	check(gun.audio_shots_played==gun.shots_fired,"Burst count matches actual shots")
	check(gun.shot_audio.max_polyphony==10 and gun.shot_audio.get_parent()==gun,"Bounded reusable emitter")
	var controls:=mission.get_node("FieldControls");controls.set_menu_open(true)
	check(not gun.shot_audio.playing,"Menu clears shot tails")
	var side:=rig.shoulder_side
	await key(KEY_Q);check(rig.shoulder_side==side,"Menu blocks shoulder switch")
	controls.set_menu_open(false);Input.action_release("aim");gun.unequip();await ticks(120)
	check(not rig.firearm_equipped and absf(rig.get_camera().fov-70)<.1,"Stow restores normal field view")
	check(not gun.shot_audio.playing,"Stow is silent")
	mission.queue_free();await ticks(3)
	print("RESULT|",passed,"|",failed)
	quit(1 if failed else 0)
