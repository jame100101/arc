extends SceneTree
## Run without a display for pose/shot regressions. A windowed run additionally
## captures real game stills when ARC_CROUCH_STILLS names a writable directory.
var checks := 0
var failures := 0
var stills := OS.get_environment("ARC_CROUCH_STILLS")

func _initialize() -> void:
	run.call_deferred()

func tick(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
	print(("PASS|" if passed else "FAIL|") + label)

func capture(name: String) -> void:
	if stills.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(stills.path_join(name + ".png"))
	check(result == OK, "Capture " + name)

func run() -> void:
	root.size = Vector2i(1280, 800)
	var mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	var pc: PlayerController = mission.player
	var gun = mission.firearm
	var rig: CameraRig = pc.get_node("CameraRig")
	await tick(30)
	pc.teleport(Vector3(0, 0.04, 12), 0.0)
	rig.yaw = 0.0
	rig.pitch = -0.10
	await tick(25)
	if gun.targets.is_empty() or not gun.pickup_from(gun.targets[0]) or not gun.equip():
		check(false, "Training rifle pickup and equip")
		quit(1)
		return
	await tick(45)
	var pose = gun.pose
	var sk: Skeleton3D = pose.get_skeleton()
	var hips := sk.find_bone("pelvis")
	var body = pose.animator.firearm_body
	var standing := sk.get_bone_global_pose(hips).origin.y
	check(body.crouch_rifle_weight == 0.0, "Standing rifle uses unchanged stance")
	Input.action_press("crouch")
	await tick(45)
	check(pc.is_crouched and body.crouch_carry_weight > 0.95, "Crouch enters low ready")
	check(standing - sk.get_bone_global_pose(hips).origin.y > 0.10, "Crouched pelvis is visibly lower than standing")
	await capture("crouch-low-ready")
	Input.action_press("move_forward")
	await tick(18)
	var max_grip := 0.0
	var min_stock := INF
	var max_speed := 0.0
	for i in 20:
		await tick(1)
		max_grip = maxf(max_grip, maxf(pose.left_error, pose.right_error))
		min_stock = minf(min_stock, pose.stock_clearance)
		max_speed = maxf(max_speed, Vector2(pc.velocity.x, pc.velocity.z).length())
	check(pc.is_crouched and max_speed > 0.2, "Crouch walking remains active")
	print("CARRY|grip=", max_grip, "|stock=", min_stock)
	check(max_grip < 0.01 and min_stock >= 0.079, "Crouch walking retains both grips and stock clearance")
	await capture("crouch-walking")
	Input.action_release("move_forward")
	Input.action_press("aim")
	await tick(45)
	check(pc.is_crouched and pose.aim_blend > 0.99 and body.crouch_carry_weight < 0.01, "Crouched ADS uses dedicated body stance without carry bias")
	for pitch in [-0.35, 0.0, 0.35]:
		rig.pitch = pitch
		await tick(24)
		print("ADS|pitch=", pitch, "|grips=", maxf(pose.left_error, pose.right_error), "|eye=", pose.eye_line_error)
		check(maxf(pose.left_error, pose.right_error) < 0.01 and pose.eye_line_error < 0.018, "Crouched ADS contacts and eye line at %s rad" % pitch)
	rig.pitch = 0.0
	await tick(24)
	await capture("crouch-ads")
	var ammo: int = gun.ammo
	check(gun.request_fire() and gun.ammo == ammo - 1, "One crouched aimed shot consumes one round")
	await tick(2)
	check(pose.recoil_gun > 0.10 and maxf(pose.left_error, pose.right_error) < 0.01, "Crouched shot recoils without either hand losing contact")
	Input.action_release("aim")
	Input.action_release("crouch")
	await tick(90)
	check(not pc.is_crouched and body.crouch_rifle_weight == 0.0 and pose.aim_blend == 0.0, "Return to standing clears the crouched layer")
	mission.queue_free()
	await tick(3)
	print("RESULT|crouched_rifle|checks=", checks, "|failures=", failures)
	quit(1 if failures else 0)
