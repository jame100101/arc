extends SceneTree
## Integration: synthetic E/G/Escape inputs. Teleport, health and collision wall
## are explicitly deterministic fixtures; clock fast-forward tests the timer contract.
var mission: Node3D
var armor: Node3D
var failures := 0
var checks := 0
func _initialize() -> void:
	run.call_deferred()
func physics(n := 1) -> void:
	for i in n:
		await physics_frame
		await process_frame
func frames(n := 1) -> void:
	for i in n: await process_frame
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1
	print(("PASS|" if value else "FAIL|") + label)
func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
func tap(code: Key) -> void:
	key(code,true)
	await frames(2)
	key(code,false)
	await frames(3)
func place(pos: Vector3) -> void:
	mission.player.teleport(pos,0.0)
	await physics(8)
func hold() -> void:
	key(KEY_E,true)
	await physics(85)
	key(KEY_E,false)
	await physics(3)
func run() -> void:
	Engine.physics_ticks_per_second = 60
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	armor = mission.armor
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics(12)
	check(armor.targets.size() == 10 and not armor.equipped and not armor.mesh_root.visible,"Ten visible fixed spawns; no initial equipped armor")
	for target in armor.targets:
		check(not target.taken and target.visual.visible and target.durability == armor.Catalog.DATA[target.slot].max_durability,"Fixed spawn visible and full durability: " + target.id)
	var first: Dictionary = armor.targets[0]
	await place(Vector3(0,0,14))
	await hold()
	check(not armor.equipped,"Far hold cannot equip")
	mission._commit(first)
	check(not armor.equipped,"Stale direct commit revalidates distance")
	await place(Vector3(2.7,0,10.0))
	check(mission.get_ui_state().interaction_id == first.id,"Nearest reachable armor owns contextual interaction")
	key(KEY_E,true)
	await physics(20)
	check(mission._hold > 0,"Real E starts armor hold")
	key(KEY_E,false)
	await physics(3)
	check(mission._hold == 0 and not armor.equipped,"Release cancels armor hold")
	key(KEY_E,true)
	await physics(20)
	await place(Vector3(0,0,14))
	check(mission._hold == 0 and not armor.equipped,"Leaving armor reach cancels hold without equipment")
	key(KEY_E,false)
	await physics(3)
	await place(Vector3(2.7,0,10.0))
	key(KEY_E,true)
	await physics(20)
	await tap(KEY_ESCAPE)
	check(paused and mission._hold == 0,"Pause cancels armor hold")
	await tap(KEY_ESCAPE)
	await physics(85)
	check(not armor.equipped,"Held E cannot leak through menu resume")
	key(KEY_E,false)
	await physics(3)
	# Fixture: opaque collision wall directly between torso and armor.
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2,2,0.1)
	collision.shape = box
	wall.add_child(collision)
	mission.add_child(wall)
	wall.global_position = Vector3(2.7,1,9.5)
	await physics(3)
	check(not mission._line_of_sight(first),"Fixture wall blocks armor line of sight")
	await hold()
	check(not armor.equipped,"Blocked line of sight prevents equip")
	wall.queue_free()
	await physics(3)
	var vitals: Node = mission.get_node("FieldVitals")
	vitals.health = 0
	await hold()
	check(not armor.equipped,"Dead character cannot equip")
	vitals.reset_for_run()
	await hold()
	check(armor.equipped and armor.durability == 180 and first.taken and not first.visual.visible,"Live reachable E hold equips and consumes spawn")
	check(armor.mesh_root.visible and armor.mesh_root.get_parent() is Skeleton3D,"Equipped visual is actually parented to character skeleton")
	check(armor.mesh_root.get_child_count() == 2,"Chest has two articulated attachment groups; shoulders are separate")
	for attachment in armor.mesh_root.get_children():
		check(attachment is BoneAttachment3D and attachment.get_bone_idx() >= 0 and attachment.get_child_count() > 0,"Bone attachment resolves with visible geometry: " + attachment.name)
	check(not armor.equip_from(first),"Consumed pickup cannot double equip")
	check(not armor.can_equip(armor.targets[1]),"Same full armor is blocked")
	check(armor.absorb_damage(100) == 40 and armor.durability == 140,"100 damage absorbs exactly 40 with finite durability")
	check(armor.can_equip(armor.targets[1]),"Worn armor allows better replacement")
	check(armor.absorb_damage(1000) == 140 and armor.durability == 0,"Absorption capped by remaining durability")
	check(armor.absorb_damage(100) == 0 and armor.get_state().broken,"Broken equipped armor absorbs nothing")
	# Fixture: advance only armor clock to exact respawn boundaries.
	first.remaining = 25.0
	armor._physics_process(24.99)
	check(first.taken,"Spawn stays consumed before 25 seconds")
	armor._physics_process(0.02)
	check(not first.taken and first.visual.visible and first.durability == 180,"Ground armor respawns after 25 seconds at full durability")
	await hold()
	check(armor.durability == 180 and first.taken,"Fresh hold replaces worn armor")
	var remaining: float = first.remaining
	await tap(KEY_ESCAPE)
	await frames(40)
	check(paused and is_equal_approx(first.remaining,remaining),"Pause freezes ground respawn countdown")
	await tap(KEY_ESCAPE)
	vitals.health = 100
	vitals._on_landed(7.75,1)
	check(vitals.health == 40 and armor.durability == 140,"Real landing damage path applies 40% absorption to health")
	await tap(KEY_G)
	await physics(3)
	check(not armor.equipped and not armor.mesh_root.visible and armor.targets.size() == 11,"Real G drops equipped armor and removes worn visual")
	var dropped: Dictionary = armor.targets.back()
	check(not dropped.respawns and dropped.durability == 140,"Drop preserves exact worn durability")
	await hold()
	check(armor.equipped and armor.durability == 140 and armor.targets.size() == 10 and dropped.get("taken",false),"E re-picks drop once with preserved durability")
	await tap(KEY_G)
	await physics(3)
	mission.restart_run()
	await physics(3)
	check(not armor.equipped and armor.durability == 0 and not armor.mesh_root.visible and armor.targets.size() == 10,"Restart removes equipment and all dropped objects")
	check(not armor.targets[0].taken and not armor.targets[1].taken,"Restart restores both fixed pickups")
	# Fixture: approach reset spawn, then inject an extreme landing through real vitals.
	await place(Vector3(2.7,0,10.0))
	await hold()
	check(armor.equipped and armor.durability == 180 and vitals.health == vitals.max_health,"Fatal-impact fixture starts with full health and full equipped armor")
	vitals._on_landed(100.0,1)
	check(vitals.health == 0 and not mission.player.input_enabled and not mission._character_can_act(),"Extreme fall still incapacitates despite full armor")
	check(armor.durability == 0 and armor.get_state().broken,"Extreme fall consumes only finite 180 armor durability")
	print("ARMOR_SUMMARY|checks=%d|failures=%d" % [checks,failures])
	quit(1 if failures else 0)
