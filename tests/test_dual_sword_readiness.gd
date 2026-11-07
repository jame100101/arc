extends SceneTree
## Actual field_run modifier/controller tests. Pickups and teleports are setup
## fixtures; no pose replacement, synthetic ready flag or fabricated grip data.
var mission: Node3D
var combat: Node3D
var pc: PlayerController
var vitals: FieldVitals
var model: CharacterAnimator
var pose: MeleePoseModifier
var target: StaticBody3D
var started: Array[Dictionary] = []
var hits: Array[Dictionary] = []
var passed := 0
var failed := 0
var last_dual_contacts: Dictionary = {}
var last_rendered_wrists: Dictionary = {}
var first_equip_frames: Array[Dictionary] = []
const FIRST_EQUIP_TIMEOUT_FRAMES := 240
var tracking_first_equip := false
var first_equip_completed := false

func _initialize(): run.call_deferred()
func check(ok: bool, label: String, detail := ""):
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + label + "|" + detail)
func ticks(n: int):
 for i in n:
  await physics_frame
  await process_frame
func release():
 for action in ["melee_attack", "melee_attack_left", "aim", "interact", "jump", "roll", "move_forward"]: Input.action_release(action)
func actual_grip_error(side: String) -> float:
 var sk := model.skeleton
 var index := sk.get_bone_rest(sk.find_bone("index_01_" + side)).origin
 var pinky := sk.get_bone_rest(sk.find_bone("pinky_01_" + side)).origin
 var across := (index - pinky).normalized()
 var along := ((index + pinky) * 0.5).slide(across).normalized()
 var out := along.cross(across).normalized() * (-1.0 if side == "l" else 1.0)
 var actual := sk.get_bone_global_pose(sk.find_bone("hand_" + side)) * (along * 0.087 - out * 0.025)
 var weapon: Node3D = pose.off_weapon if side == "l" else pose.weapon
 return actual.distance_to(weapon.transform.origin)
func capture_rendered_contacts():
 last_rendered_wrists = {"r":model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone("hand_r")).origin - pc.global_position, "l":model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone("hand_l")).origin - pc.global_position, "carry":pose.carry_mode, "dual":pose.dual_wield, "ready":pose.is_dual_combat_ready()}
 if tracking_first_equip:
  first_equip_frames.append(last_rendered_wrists.duplicate())
  if last_rendered_wrists.ready:
   first_equip_completed = true
   tracking_first_equip = false
  elif first_equip_frames.size() >= FIRST_EQUIP_TIMEOUT_FRAMES:tracking_first_equip = false
 # SkeletonModifier3D restores its input bones after publishing the rendered
 # result. Observe real output bones here, never the restored base animation.
 if pose.dual_wield:
  last_dual_contacts = {"right_error":actual_grip_error("r"), "left_error":actual_grip_error("l"), "ready":pose.is_dual_combat_ready(), "carry":pose.carry_mode}
func events(e: Dictionary):
 if e.event == "attack_started":
  var event := e.duplicate(true)
  event["ready"] = pose.is_dual_combat_ready() if combat.dual_wield else true
  event["right_error"] = last_dual_contacts.get("right_error", INF) if combat.dual_wield else 0.0
  event["left_error"] = last_dual_contacts.get("left_error", INF) if combat.dual_wield else 0.0
  started.append(event)
 elif e.event == "hit": hits.append(e.duplicate(true))
func prepare_draw():
 release();combat.cancel_combat()
 pc.state = PlayerController.State.GROUND;pc.is_pushing = false;pc.input_enabled = true
 mission.completed = false
 mission.get_node("FieldControls").set_menu_open(false)
 combat.stow_weapon("off");combat.equip_weapon("sword")
 pc.teleport(Vector3(3.2, 0.04, 13.9), PI);pc.get_node("CameraRig").yaw = PI
 vitals.reset_for_run();vitals.recovery_per_second = 0.0
 await ticks(45)
 target.reset_target();started.clear();hits.clear()
 last_dual_contacts.clear()
 var equipped := false
 if first_equip_frames.is_empty():
  first_equip_frames.append(last_rendered_wrists.duplicate())
  tracking_first_equip = true
  # The first visible switch uses actual X key delivery, not a reset flag.
  for down in [true,false]:
   var event := InputEventKey.new();event.physical_keycode = KEY_X;event.keycode = KEY_X;event.pressed = down;Input.parse_input_event(event)
  await ticks(1)
  equipped = combat.dual_wield
 else:equipped = combat.equip_weapon("sword_off")
 check(equipped, "Dual equip fixture succeeds")
 check(not pose.is_dual_combat_ready(), "Dual equip synchronously invalidates previous rendered readiness")
func tap(button: int):
 for down in [true, false]:
  var e := InputEventMouseButton.new();e.button_index = button;e.pressed = down;Input.parse_input_event(e)
func wait_started() -> bool:
 for i in 180:
  if not started.is_empty(): return true
  await ticks(1)
 return false
func test_draw_edge(button: int, held: bool):
 await prepare_draw()
 var old_id: int = combat.attack_id
 var energy: float = vitals.energy
 var target_hits: int = target.hit_count
 var label := ("Held " if held else "Tap ") + ("MMB" if button == MOUSE_BUTTON_MIDDLE else "LMB")
 if held: Input.action_press("melee_attack_left" if button == MOUSE_BUTTON_MIDDLE else "melee_attack")
 else: tap(button)
 await ticks(1)
 check(combat.get_state().draw_attack_buffered and combat.phase == "idle" and combat.attack_id == old_id, label + " stores one edge without starting a floating blade")
 check(vitals.energy == energy and target.hit_count == target_hits, label + " spends no stamina and deals no damage before acquisition")
 check(not combat.request_attack("r") and not combat.request_attack("l"), label + " pending request cannot be overwritten or stacked")
 var clean := true
 var pending_frames := 0
 for i in 180:
  if not started.is_empty(): break
  pending_frames += 1
  clean = clean and combat.phase == "idle" and combat.attack_id == old_id and vitals.energy == energy and target.hit_count == target_hits
  await ticks(1)
 check(clean and pending_frames > 5, label + " remains harmless throughout real multi-frame draw", str(pending_frames))
 check(started.size() == 1 and started[0].ready and started[0].right_error < 0.003 and started[0].left_error < 0.003, label + " starts only after both actual own palms reach their hilts", str(started))
 check(combat.attack_hand == ("l" if button == MOUSE_BUTTON_MIDDLE else "r") and vitals.energy == energy - 22.0 and combat.attack_id == old_id + 1, label + " preserves selected hand and charges one canonical stroke")
 await ticks(150)
 check(started.size() == 1 and combat.phase == "idle" and not combat.get_state().attack_buffered, label + " never becomes held autofire or a second buffered stroke")
 check(target.hit_count == target_hits + 1 and hits.size() == 1 and target.health == target.max_health - 95, label + " produces exactly one real animated swept hit after contact")
 release();await ticks(2)
func test_first_equip_continuity():
 check(first_equip_completed and not tracking_first_equip and not first_equip_frames.is_empty() and first_equip_frames[-1].ready, "First-X trace reaches actual public readiness before bounded timeout", str({"completed":first_equip_completed,"frames":first_equip_frames.size(),"timeout_frames":FIRST_EQUIP_TIMEOUT_FRAMES}))
 var maximum := {"r":0.0,"l":0.0}
 var first := {"r":0.0,"l":0.0}
 var transition_index := -1
 for side in ["r","l"]:
  for i in range(1,first_equip_frames.size()):
   var step: float = (first_equip_frames[i][side] as Vector3).distance_to(first_equip_frames[i-1][side])
   maximum[side] = maxf(maximum[side],step)
   if first_equip_frames[i].dual and not first_equip_frames[i-1].dual:
    first[side] = step
    transition_index = i
 check(transition_index > 0 and first_equip_frames.size() >= 30 and maximum.r < 0.15 and maximum.l < 0.15,"First visible singlehand-to-dual switch includes its initial wrist samples without a snap",str({"first_step":first,"max_step":maximum,"frames":first_equip_frames.size(),"transition_index":transition_index}))
 var output := OS.get_environment("DUAL_READINESS_OUTPUT")
 if output != "":
  var data := []
  for frame in first_equip_frames:
   data.append({"r":[frame.r.x,frame.r.y,frame.r.z],"l":[frame.l.x,frame.l.y,frame.l.z],"carry":frame.carry,"dual":frame.dual,"ready":frame.ready})
  var file := FileAccess.open(output + "/first_equip_wrists.json",FileAccess.WRITE)
  if file:file.store_string(JSON.stringify({"first_step":first,"max_step":maximum,"transition_index":transition_index,"completed":first_equip_completed,"timeout_frames":FIRST_EQUIP_TIMEOUT_FRAMES,"frames":data},"  "))
func test_first_frame_request_and_guard():
 await prepare_draw()
 var energy: float = vitals.energy
 var id: int = combat.attack_id
 check(combat.request_attack("l") and combat.phase == "idle" and combat.attack_id == id and vitals.energy == energy, "Direct request immediately after equip buffers before any modifier frame")
 combat.cancel_combat()
 check(not combat.get_state().draw_attack_buffered, "Explicit cancel clears unspent draw request")
 # Direct collision entry point must be harmless even if an integration uses
 # stale attack endpoints before acquisition. The target is real physics.
 combat._attack_spec = {"damage":95}
 var target_hits: int = target.hit_count
 combat._sweep(target.global_position + Vector3(0,1.15,-0.5), target.global_position + Vector3(0,1.15,0.5))
 check(target.hit_count == target_hits and not combat._sweep_valid, "Unacquired direct sweep cannot damage a real target")
 Input.action_press("aim");await ticks(2)
 check(combat.phase == "idle" and vitals.energy == energy, "Held guard neither activates nor drains stamina during acquisition")
 combat.phase = "block"
 var incoming: Dictionary = combat.receive_attack(100, pc.global_position + pc.get_facing_forward() * 2.0, 40.0)
 check(not incoming.blocked and incoming.absorbed == 0 and incoming.damage == 100 and vitals.energy == energy, "Stale block phase cannot guard using unacquired dual blades")
 combat.phase = "idle"
 await ticks(100)
 check(pose.is_dual_combat_ready() and combat.phase == "block", "Held guard activates normally after actual acquisition")
 incoming = combat.receive_attack(100, pc.global_position + pc.get_facing_forward() * 2.0, 40.0)
 check(incoming.blocked and incoming.absorbed == 60 and incoming.damage == 40, "Acquired dual guard retains original sword resistance")
 release();combat.cancel_combat()
func test_cancellation():
 for reason in ["stow", "switch", "death", "menu", "roll", "jump", "push", "interact", "disabled", "completed", "obstruction"]:
  await prepare_draw()
  var energy: float = vitals.energy
  check(combat.request_attack("l"), reason + " has one pending left acquisition request")
  var wall: StaticBody3D
  if reason == "stow": combat.stow_weapon("off")
  elif reason == "switch": combat.equip_weapon("axe")
  elif reason == "death": vitals.health = 0
  elif reason == "menu": mission.get_node("FieldControls").set_menu_open(true)
  elif reason == "roll": pc.state = PlayerController.State.ROLL
  elif reason == "jump": pc.state = PlayerController.State.AIR
  elif reason == "push": pc.is_pushing = true
  elif reason == "interact": Input.action_press("interact")
  elif reason == "disabled": pc.input_enabled = false
  elif reason == "completed": mission.completed = true
  else:
   # A real world collider intersects the clearance root path while drawing.
   await ticks(3)
   wall = StaticBody3D.new();wall.collision_layer = 1;wall.collision_mask = 0
   var cs := CollisionShape3D.new();var box := BoxShape3D.new();box.size = Vector3(2.0, 2.5, 2.0);cs.shape = box
   wall.add_child(cs);mission.add_child(wall);wall.global_position = pc.global_position + Vector3.UP * 1.3
   await physics_frame
  combat._physics_process(1.0 / 60.0)
  check(not combat.get_state().draw_attack_buffered and not combat.get_state().attack_buffered and combat.phase == "idle" and started.is_empty() and vitals.energy == energy, reason + " cancels pending draw with no stamina or attack ID charge")
  if is_instance_valid(wall): wall.queue_free()
  release();mission.completed = false;pc.state = PlayerController.State.GROUND;pc.is_pushing = false;pc.input_enabled = true
  mission.get_node("FieldControls").set_menu_open(false);vitals.reset_for_run()
  pc.teleport(Vector3(3.2,0.04,13.9), PI)
  await ticks(100)
  check(started.is_empty() and not combat.get_state().attack_buffered, reason + " never resurrects a cancelled request after recovery")
func test_after_traversal():
 for action in ["jump", "roll"]:
  await prepare_draw();await ticks(100)
  pc.teleport(Vector3(3.2,0.04,11.0), PI);await ticks(20)
  Input.action_press(action);await ticks(2);Input.action_release(action)
  var saw_protected := pc.state != PlayerController.State.GROUND
  var landed := false
  for i in 180:
   saw_protected = saw_protected or pc.state != PlayerController.State.GROUND
   if saw_protected and combat._can_act():landed = true;break
   await ticks(1)
  check(saw_protected and landed and not pose.is_dual_combat_ready(), action + " returns authority before its actual draw/acquisition has completed")
  var energy: float = vitals.energy
  var old_id: int = combat.attack_id
  tap(MOUSE_BUTTON_MIDDLE);await ticks(1)
  check(combat.get_state().draw_attack_buffered and started.is_empty() and combat.attack_id == old_id and vitals.energy == energy, action + " immediate return MMB waits without cost")
  check(await wait_started(), action + " pending return MMB eventually starts")
  check(started.size() == 1 and started[0].attack_hand == "l" and started[0].ready and started[0].left_error < 0.003 and started[0].right_error < 0.003, action + " preserves left selection and both actual contacts", str(started))
  await ticks(150)
  check(started.size() == 1 and combat.phase == "idle" and vitals.energy == energy - 22.0, action + " return edge buys exactly one attack")
func test_stamina_recheck_and_singlehand():
 await prepare_draw();combat.request_attack("l");vitals.energy = 0.0
 await ticks(120)
 check(started.is_empty() and not combat.get_state().draw_attack_buffered, "Stamina is rechecked when acquisition completes and failed request is consumed")
 vitals.energy = 275.0;await ticks(100)
 check(started.is_empty(), "Energy recovery cannot revive an expired acquisition request")
 for kind in ["sword", "axe", "spear"]:
  release();combat.cancel_combat();combat.stow_weapon("off");combat.equip_weapon(kind);vitals.energy = 275.0
  var id: int = combat.attack_id
  check(combat.request_attack() and combat.phase == "windup" and combat.attack_id == id + 1 and vitals.energy == 275.0 - float(combat.Catalog.DATA[kind].cost), kind + " retains immediate original singlehand attack and cost")
  combat.cancel_combat()
func run():
 Engine.physics_ticks_per_second = 60
 mission = load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene = mission
 combat = mission.melee;pc = mission.player;vitals = mission.get_node("FieldVitals");model = pc.get_node("Model");pose = model.melee_pose;target = combat.training_targets[0]
 pose.modification_processed.connect(capture_rendered_contacts)
 combat.combat_event.connect(events);Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
 await ticks(15)
 for item in combat.targets: combat.pickup_from(item)
 for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
  await test_draw_edge(button, false)
  await test_draw_edge(button, true)
 test_first_equip_continuity()
 await test_first_frame_request_and_guard()
 await test_cancellation()
 await test_after_traversal()
 await test_stamina_recheck_and_singlehand()
 print("RESULT|DUAL_SWORD_READINESS|passed=%d|failed=%d" % [passed,failed]);quit(1 if failed else 0)
