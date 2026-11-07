extends SceneTree
## State/physics fixtures are explicit. Runtime video uses normal input separately.
var mission:Node3D
var m:Node3D
var pc:PlayerController
var vitals:FieldVitals
var passed:=0
var failed:=0
func _initialize() -> void:run.call_deferred()
func check(ok:bool,label:String) -> void:
	if ok:passed+=1;print("PASS|",label)
	else:failed+=1;push_error("FAIL|"+label)
func ticks(n:int) -> void:
	for i in n:await physics_frame;await process_frame
func key(code:Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;Input.parse_input_event(e);await ticks(1)
func release() -> void:
	Input.action_release("aim");Input.action_release("melee_attack");Input.action_release("interact")
func reset() -> void:
	release();mission.restart_run();await ticks(8)
func acquire_all() -> void:
	for item in m.targets:check(m.pickup_from(item),"Acquire "+str(item.weapon))
func run() -> void:
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	m=mission.melee;pc=mission.player;vitals=mission.get_node("FieldVitals")
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await ticks(10)
	check(m.items.is_empty() and m.main_hand=="","No invented starting weapons")
	check(m.targets.size()==4,"Four real ground pickup records")
	# Actual hold/release pickup through mission authority, position is a fixture.
	pc.teleport(Vector3(-2,0.04,14.0),PI);await ticks(12)
	Input.action_press("interact");await ticks(35);Input.action_release("interact");await ticks(2)
	check(m.items.is_empty(),"Early pickup release cancels")
	Input.action_press("interact");await ticks(85);Input.action_release("interact");await ticks(4)
	check(m.main_hand=="sword" and m.items.size()==1,"Held E acquires/equips actual sword")
	check(mission.get_node("HUD")._toast.contains("裂光剑") and mission.get_node("HUD")._toast_remaining>0.0,"Weapon pickup confirmation survives committed event ordering")
	check(not m.pickup_from(m.targets[0]),"Duplicate pickup rejected")
	await reset();await acquire_all()
	check(m.items.size()==4 and m.main_hand=="sword" and m.off_hand=="shield","Primary and offhand equipped")
	for item in m.items:
		check(item.span==m.Catalog.DATA[item.kind].span,"Canonical bag footprint "+str(item.kind))
	check(m.toggle_grip() and m.two_handed and m.off_hand=="","Two hands safely stows shield")
	check(m.items[m._find("shield")].grid==3,"Stowed shield owns real bag cells")
	check(m.toggle_grip() and not m.two_handed,"Return one-handed")
	check(m.equip_weapon("spear") and not m.two_handed,"Spear equipped one-handed")
	check(not m.toggle_grip() and not m.two_handed,"Spear strictly rejects two-handed")
	check(m.equip_weapon("shield") and m.off_hand=="shield","Spear plus shield allowed")
	check(not m.move_item("axe",3,Vector2i(9,5)),"Oversize grid move rejected")
	check(not m.move_item("axe",2,Vector2i(0,0)),"Wrong bag rejected")
	check(m.stow_weapon("off"),"Shield stow")
	var shield_cell:Vector2i=m.items[m._find("shield")].cell
	check(not m.move_item("axe",3,shield_cell),"Real weapon overlap rejected")
	check(m.move_item("spear",3,Vector2i(9,0)) and m.main_hand=="","Equipped slot drag stows at exact cell")
	check(m.equip_weapon("sword"),"Re-equip sword")
	await ticks(10)
	# Attack stamina/start/repeat/swap gates.
	var energy:float=vitals.energy
	check(m.request_attack(),"Attack starts")
	check(is_equal_approx(vitals.energy,energy-22.0),"Attack spends real stamina")
	check(m.request_attack(),"One follow-up press buffers during one-hand windup")
	check(is_equal_approx(vitals.energy,energy-22.0),"Buffered attack has no prepaid stamina")
	check(not m.request_attack(),"Full one-slot attack buffer rejects repeated starts")
	check(not m.equip_weapon("axe") and not m.toggle_grip(),"Weapon/grip swap rejected mid attack")
	check(not m.move_item("sword",3,Vector2i(9,0)),"Inventory move rejected mid attack")
	# Recovery duration is authored in the catalog; allow phase-boundary tick
	# rounding rather than assuming the superseded one-second sword attack.
	var attack_seconds:float=m._attack_spec.windup+m._attack_spec.attack+m._attack_spec.recovery
	await ticks(ceili(attack_seconds*2.0*Engine.physics_ticks_per_second)+4)
	check(m.phase=="idle","Buffered pair finishes windup/active/recovery")
	vitals.energy=1.0;check(not m.request_attack(),"Attack cannot start without stamina")
	vitals.energy=275.0
	# Actual animated/swept target hit, no direct damage injection.
	pc.teleport(Vector3(3.2,0.04,13.9),PI);pc.get_node("CameraRig").yaw=PI
	await ticks(30)
	var target:StaticBody3D=m.training_targets[0]
	for kind in ["sword","axe","spear"]:
		for grip in ([false,true] if kind!="spear" else [false]):
			m.cancel_combat();m.equip_weapon(kind)
			if grip:m.toggle_grip()
			target.reset_target();vitals.energy=275
			await ticks(12)
			var count:int=target.hit_count
			check(m.request_attack(),"Animated attack starts "+kind+str(grip))
			await ticks(100)
			check(target.hit_count==count+1,"Exactly one swept hit "+kind+str(grip))
			var expected:int=m.Catalog.DATA[kind].two_damage if grip else m.Catalog.DATA[kind].damage
			check(target.health==target.max_health-expected,"Correct actual target damage "+kind+str(grip))
			check(m.pose.get_weapon_tip_world().is_finite(),"Finite weapon transform "+kind)
	# A physical wall between real blade and target must block every attack.
	m.cancel_combat();m.equip_weapon("sword");vitals.energy=275
	var wall:=StaticBody3D.new();wall.collision_layer=1;wall.position=Vector3(3.2,1.0,14.52)
	var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(3.0,2.0,0.12);collision.shape=shape;wall.add_child(collision);mission.add_child(wall)
	await ticks(12)
	var before_wall:int=target.hit_count
	var started:bool=m.request_attack()
	await ticks(90)
	check(target.hit_count==before_wall,"Physical world wall prevents all target damage")
	check(not started or m.last_event=="world_contact","Wall either gates start or stops actual swing")
	wall.queue_free();await ticks(20)
	check(not m.obstructed,"Natural pose clearance recovers after obstacle removed")
	# Held input produces one attack only, never a hidden auto-fire loop.
	m.cancel_combat();vitals.energy=275;var count_before:int=m.attack_id
	Input.action_press("melee_attack");await ticks(150)
	check(m.attack_id==count_before+1,"Holding mouse attack does not spam repeated attacks")
	Input.action_release("melee_attack");await ticks(4)
	Input.action_press("interact");check(not m.request_attack(),"Interaction and attack cannot run together")
	Input.action_release("interact");await ticks(3)
	check(pc.collision_mask & 8 != 0,"Training target body physically blocks the player")
	# Directional guard uses real HP and stamina. Damage call is explicit fixture.
	m.cancel_combat();m.equip_weapon("sword");m.equip_weapon("shield");vitals.energy=275
	Input.action_press("aim");await ticks(5)
	check(m.phase=="block","Right mouse becomes guard")
	var before:int=vitals.health
	var result:Dictionary=m.receive_attack(100,pc.global_position+pc.get_facing_forward()*2.0,40)
	check(result.blocked and result.damage==0 and vitals.health==before,"Shield blocks frontal damage")
	result=m.receive_attack(100,pc.global_position-pc.get_facing_forward()*2.0,40)
	check(not result.blocked and result.damage==100,"Shield cannot block behind player")
	Input.action_release("aim");await ticks(3);m.stow_weapon("off")
	Input.action_press("aim");await ticks(3)
	result=m.receive_attack(100,pc.global_position+pc.get_facing_forward()*2.0,40)
	check(result.absorbed==60 and result.damage==40,"One-handed sword partial guard")
	Input.action_release("aim");await ticks(3);m.toggle_grip()
	Input.action_press("aim");await ticks(3)
	result=m.receive_attack(100,pc.global_position+pc.get_facing_forward()*2.0,40)
	check(result.absorbed==82 and result.damage==18,"Two-handed sword stronger guard")
	vitals.energy=2.0
	result=m.receive_attack(100,pc.global_position+pc.get_facing_forward()*2.0,40)
	check(m.phase=="stagger" and result.damage==100 and m.guard_break_count==1,"Insufficient stamina guard break")
	await ticks(50);release();await ticks(3)
	# Actual visible striker geometry hits only the reached player collider.
	m.cancel_combat();m.equip_weapon("shield");vitals.energy=275
	var rig:StaticBody3D=m.training_targets[1]
	pc.teleport(Vector3(7.5,0.04,13.65),PI);pc.get_node("CameraRig").yaw=PI
	await ticks(15);Input.action_press("aim");await ticks(12)
	var live_hp:int=vitals.health;var live_blocks:int=m.blocked_count
	rig.armed=true;rig.clock=0.0
	await ticks(140)
	check(vitals.health==live_hp and m.blocked_count==live_blocks+1,"Visible training club reaches collider and is shield blocked")
	Input.action_release("aim");await ticks(130)
	check(vitals.health==live_hp-100,"Same visible training club actually hurts unguarded player")
	pc.teleport(Vector3(7.5,0.04,12.9),PI);rig.clock=0.0;await ticks(15)
	live_hp=vitals.health;await ticks(140)
	check(vitals.health==live_hp,"Club cannot damage a player beyond its physical reach")
	rig.armed=false;await ticks(3)
	# Menu cancellation and held button latch.
	m.cancel_combat();vitals.energy=275;check(m.request_attack(),"Attack before menu")
	var controls:Node=mission.get_node("FieldControls")
	controls.set_menu_open(true);check(m.phase=="idle","Menu cancels current attack")
	Input.action_press("melee_attack");Input.action_press("aim");controls.set_menu_open(false)
	var attack_before:int=m.attack_id
	await ticks(10);check(m.phase=="idle" and m.attack_id==attack_before,"Held UI click/guard never leaks on resume")
	release();await ticks(3)
	# Full-body moves suppress pose and cancel attack; don't claim drawn stow mesh.
	pc.state=PlayerController.State.ROLL;m._physics_process(0.016)
	check(not m.pose.combat_enabled and m.phase=="idle","Roll suppresses combat layer")
	pc.state=PlayerController.State.GROUND
	vitals.apply_combat_damage(99999);m._physics_process(0.016)
	check(vitals.health==0 and not m.request_attack() and not m.pose.combat_enabled,"Death gates attacks and mesh")
	await reset()
	check(m.items.is_empty() and m.main_hand=="" and m.off_hand=="" and not m.two_handed,"Redeploy resets canonical inventory")
	check(m.targets.all(func(t):return not t.taken),"Redeploy restores pickup visuals")
	check(m.training_targets.all(func(t):return t.health==t.max_health and not t.armed),"Redeploy resets training targets safely")
	check(mission.armor.get_state().equipped_count==0,"Nine armor state preserved/reset")
	print("RESULT|MELEE|passed=",passed,"|failed=",failed)
	quit(1 if failed else 0)
