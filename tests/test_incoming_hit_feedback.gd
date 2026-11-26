extends SceneTree
## Training contact is real; positioning and shield pickup are explicit fixtures.
var failures := 0
func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func check(ok: bool, label: String) -> void:
	print(("PASS|" if ok else "FAIL|")+label)
	if not ok: failures+=1

func run() -> void:
	var scene: Node3D = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(scene)
	current_scene=scene
	await ticks(10)
	var melee: Node3D = scene.get("melee")
	var pc: PlayerController = scene.get("player")
	var hud := scene.get_node("HUD")
	var vitals := scene.get_node("FieldVitals") as FieldVitals
	var rig: StaticBody3D = melee.get("training_targets")[1]
	pc.teleport(Vector3(7.5,0.04,13.65),PI)
	pc.get_node("CameraRig").yaw=PI
	await ticks(18)
	var original := vitals.health
	var toggle := InputEventKey.new()
	toggle.physical_keycode=KEY_T
	toggle.keycode=KEY_T
	toggle.pressed=true
	Input.parse_input_event(toggle)
	await ticks(1)
	toggle=toggle.duplicate()
	toggle.pressed=false
	Input.parse_input_event(toggle)
	check(bool(rig.get("armed")),"Training striker armed by normal T input")
	for i in 150:
		if vitals.health<original: break
		await ticks(1)
	check(vitals.health==original-100,"real club contact subtracts 100")
	check(hud.get("_toast")=="训练命中 · -100","Training toast unchanged")
	rig.set("armed",false)
	var shield: Dictionary = {}
	for row: Dictionary in melee.get("targets"):
		if row.get("weapon")=="shield": shield=row;break
	check(not shield.is_empty() and melee.pickup_from(shield),"existing shield equipped in fixture")
	Input.action_press("aim")
	await ticks(12)
	check(melee.get("phase")=="block","normal aim enters shield block")
	var guard: Dictionary=melee.receive_attack(60,pc.global_position+pc.get_facing_forward()*2,40.0)
	check(guard.damage==0 and guard.absorbed==60 and vitals.health==original-100,"guard arithmetic unchanged")
	check(hud.get("_toast")=="格挡 · 吸收 60 / 60","guard toast unchanged")
	Input.action_release("aim")
	await ticks(3)
	var ordinary: Dictionary=melee.receive_attack(70,pc.global_position-pc.get_facing_forward()*2)
	check(ordinary.damage==70 and vitals.health==original-170,"default unguarded arithmetic unchanged")
	check(hud.get("_toast")=="受到伤害 · -70","default toast identifies damage")
	quit(1 if failures else 0)
