## Retained onehand audio/contact regression; dual side-specific tests are separate.
extends SceneTree
## No-sound regression. Teleports and inventory are explicit fixtures.
## Listen to ALL audio player node types from startup, including freed one-shots.
## Hit cases use runtime request_attack and live animated collision sweeps.
## Rejected-hit and repeated-contact cases retain actual collider/ray authority.
var mission: Node3D
var combat: Node3D
var pc: PlayerController
var vitals: FieldVitals
var target: StaticBody3D
var passed := 0
var failed := 0
var audio_created := 0
var accepted_events := 0
var contact_holds: Array[float] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String, detail := "") -> void:
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + label + "|" + detail)
func ticks(n: int) -> void:
 for i in n:
  await physics_frame
  await process_frame
func on_child(node: Node) -> void:
 if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D: audio_created += 1
func on_event(event: Dictionary) -> void:
 if event.get("event", "") != "hit": return
 accepted_events += 1
 contact_holds.append(combat._hitstop_remaining)
func contact_response_active() -> bool:
 return combat._hitstop_remaining > 0.0 or combat._contact_release_duration > 0.0 or target._recoil_elapsed < target.RECOIL_DURATION
func setup(kind: String, two: bool, point := Vector3(3.2, 0.04, 13.9)) -> void:
 for action in ["move_right", "move_forward", "melee_attack", "aim", "interact"]: Input.action_release(action)
 combat.cancel_combat()
 combat.equip_weapon(kind)
 if combat.two_handed != two: combat.toggle_grip()
 pc.teleport(point, PI)
 pc.get_node("CameraRig").yaw = PI
 target.reset_target()
 vitals.energy = 275.0
 await ticks(40)
func test_hit(kind: String, two: bool) -> void:
 await setup(kind, two)
 var label := "%s/%dh" % [kind, 2 if two else 1]
 var effects_before: int = combat.contact_feedback_count
 var audio_before := audio_created
 var events_before := accepted_events
 var hits_before: int = target.hit_count
 check(combat.request_attack(), "Runtime attack starts " + label)
 var hit_seen := false
 for i in 100:
  await ticks(1)
  if combat.contact_feedback_count > effects_before:
   hit_seen = true
   break
 check(hit_seen and target.hit_count == hits_before + 1, "Actual animated sweep accepts one target hit " + label)
 if not hit_seen:
  await ticks(100)
  return
 check(combat.contact_feedback_count == effects_before + 1 and audio_created == 0 and accepted_events == events_before + 1,
  "One accepted contact creates exactly one feedback with no sound " + label,
  "feedback=%d audio=%d events=%d" % [combat.contact_feedback_count-effects_before,audio_created-audio_before,accepted_events-events_before])
 var expected := (0.085 if two else 0.060) if kind == "axe" else ((0.070 if two else 0.065) if kind == "sword" else 0.035)
 check(not contact_holds.is_empty() and absf(contact_holds[-1] - expected) < 0.00001 and audio_created == 0, "Contact schedules correct local hold without audio " + label,
  "hold=%.5fs audio_created=%d" % [contact_holds[-1] if not contact_holds.is_empty() else -1.0, audio_created])
 # The accepted hit can occur on an interpolated blade sample even when
 # the end-of-frame segment has already passed the collider. Replay a ray
 # through the recorded real contact into the same target's plate center.
 # This tests repeated contact authority without assuming endpoint overlap.
 var confirmed_tip: Vector3 = target.global_position + Vector3.UP * 1.15
 var toward_center: Vector3 = (confirmed_tip - combat.last_contact).normalized()
 var confirmed_base: Vector3 = combat.last_contact - toward_center * 0.05
 var phase_time_before: float = combat.phase_time
 var start := pc.global_position
 var target_transform := target.global_transform
 var collision_transforms: Array[Transform3D] = []
 for child in target.get_children():
  if child is CollisionShape3D: collision_transforms.append(child.global_transform)
 Input.action_press("move_right")
 await ticks(1)
 check(is_equal_approx(combat.phase_time, phase_time_before), "Contact pauses only attack phase time " + label)
 check(pc.global_position.distance_to(start) > 0.00001 and is_equal_approx(Engine.time_scale, 1.0),
  "Player physics advances during local hitstop " + label, "movement=%.8fm time_scale=%.2f" % [pc.global_position.distance_to(start),Engine.time_scale])
 check(target._plate_root.rotation.length() > 0.001 and target._plate_root.rotation.length() < 0.22,
  "Confirmed hit gives mounted plate a bounded silent recoil " + label, "rotation=%.5frad" % target._plate_root.rotation.length())
 var collision_unchanged: bool = target.global_transform.is_equal_approx(target_transform)
 var collision_index := 0
 for child in target.get_children():
  if child == target._plate_collision:
   collision_unchanged = collision_unchanged and child.transform.is_equal_approx(target._plate_root.transform)
   collision_index += 1
  elif child is CollisionShape3D:
   collision_unchanged = collision_unchanged and child.global_transform.is_equal_approx(collision_transforms[collision_index])
   collision_index += 1
 check(collision_unchanged, "Target body stays fixed and plate collision follows visible recoil " + label)
 Input.action_release("move_right")
 check(combat._ray(confirmed_base, confirmed_tip, 11).get("collider") == target, "Repeated-sweep fixture still intersects real target " + label)
 combat._sweep_valid = false
 combat._sweep(confirmed_base, confirmed_tip)
 combat._sweep(confirmed_base, confirmed_tip)
 await ticks(120)
 check(target.hit_count == hits_before + 1 and combat.contact_feedback_count == effects_before + 1 and audio_created == 0,
  "Repeat contact cannot duplicate hit/hold or create audio " + label)
 check(combat.phase == "idle" and is_zero_approx(combat._hitstop_remaining) and is_zero_approx(combat._contact_release_duration), "Attack, hold and eased release finish " + label)
 check(target._plate_root.rotation.is_zero_approx(), "Target plate settles exactly to rest " + label)
func test_miss() -> void:
 await setup("axe", false, Vector3(3.2, 0.04, 11.0))
 var feedback_before: int = combat.contact_feedback_count
 var audio_before := audio_created
 var hits_before: int = target.hit_count
 check(combat.request_attack(), "Miss fixture starts real attack")
 var phantom_response := false
 for tick in 150:
  await ticks(1)
  phantom_response = phantom_response or contact_response_active()
 check(target.hit_count == hits_before and combat.contact_feedback_count == feedback_before and audio_created == audio_before and not phantom_response, "Miss produces no target hit, contact sound, hold, or recoil")
func test_rejected() -> void:
 await setup("sword", false)
 var feedback_before: int = combat.contact_feedback_count
 var audio_before := audio_created
 var hits_before: int = target.hit_count
 check(combat.request_attack(), "Rejected-hit fixture starts real attack")
 target.last_attack_id = combat.attack_id
 var rejected_geometry_contacts := 0
 var phantom_response := false
 for i in 150:
  await ticks(1)
  phantom_response = phantom_response or contact_response_active()
  if combat.phase == "attack" and combat._ray(combat.pose.get_weapon_base_world(), combat.pose.get_weapon_tip_world(), 11).get("collider") == target:
   rejected_geometry_contacts += 1
 check(rejected_geometry_contacts > 0, "Rejected-hit fixture actually intersects target collider", "frames=%d" % rejected_geometry_contacts)
 check(target.hit_count == hits_before and combat.contact_feedback_count == feedback_before and audio_created == audio_before and not phantom_response, "Target-rejected hit produces no damage, sound, hold, or recoil")
func test_wall() -> void:
 await setup("sword", false)
 var wall := StaticBody3D.new();wall.collision_layer=1;wall.position=Vector3(3.2,1.0,14.52)
 var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(3.0,2.0,0.12);collision.shape=shape;wall.add_child(collision);mission.add_child(wall)
 await ticks(12)
 var feedback_before: int = combat.contact_feedback_count
 var audio_before := audio_created
 var hits_before: int = target.hit_count
 var started: bool = combat.request_attack()
 await ticks(120)
 check(target.hit_count == hits_before and combat.contact_feedback_count == feedback_before and audio_created == audio_before and is_zero_approx(combat._hitstop_remaining) and is_zero_approx(combat._contact_release_duration) and target._plate_root.rotation.is_zero_approx(), "Wall-gated or wall-contact attack produces no target contact sound, hold, or recoil", "started=%s" % started)
 wall.queue_free()
 await ticks(5)
 # Insert the wall only AFTER the attack starts, so the active swept-world
 # contact path is exercised independently of the idle clearance start gate.
 await setup("sword", false)
 check(combat.request_attack(), "Late obstacle fixture starts unobstructed attack")
 wall = StaticBody3D.new();wall.collision_layer=1;wall.position=Vector3(3.2,1.0,14.52)
 collision=CollisionShape3D.new();shape=BoxShape3D.new();shape.size=Vector3(3.0,2.0,0.12);collision.shape=shape;wall.add_child(collision);mission.add_child(wall)
 hits_before=target.hit_count
 feedback_before=combat.contact_feedback_count
 var phantom_response := false
 for tick in 120:
  await ticks(1)
  phantom_response = phantom_response or contact_response_active()
 check(combat.last_event == "world_contact" and target.hit_count == hits_before and combat.contact_feedback_count == feedback_before and not phantom_response and audio_created == 0, "Actual swept world contact stops swing without fake confirmed-hit response")
 wall.queue_free()
 await ticks(5)
func test_cancel_contact() -> void:
 await setup("axe", false)
 var feedback_before: int = combat.contact_feedback_count
 check(combat.request_attack(), "Contact cancellation fixture starts attack")
 for tick in 100:
  await ticks(1)
  if combat.contact_feedback_count > feedback_before: break
 check(combat._hitstop_remaining > 0.0 and combat._contact_release_duration > 0.0, "Cancellation fixture reaches confirmed hit response")
 var controls: Node = mission.get_node("FieldControls")
 controls.set_menu_open(true)
 check(combat.phase == "idle" and is_zero_approx(combat._hitstop_remaining) and is_zero_approx(combat._contact_release_duration), "Menu cancels pending contact hold and release immediately")
 controls.set_menu_open(false)
 target.reset_target()
 await ticks(12)
 check(combat.phase == "idle" and not contact_response_active() and audio_created == 0, "Resume and target reset leave no residual contact response")
func run() -> void:
 Engine.physics_ticks_per_second=60
 node_added.connect(on_child)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;pc=mission.player;vitals=mission.get_node("FieldVitals");target=combat.training_targets[0]
 combat.combat_event.connect(on_event)
 await ticks(10)
 check(audio_created == 0, "No audio nodes at startup")
 for pickup in combat.targets: combat.pickup_from(pickup)
 for config in [["sword",false],["axe",false],["spear",false]]:
  await test_hit(config[0], config[1])
 await test_miss()
 await test_rejected()
 await test_wall()
 await test_cancel_contact()
 check(audio_created == 0, "No audio source across all real-hit and negative cases")
 mission.queue_free()
 await ticks(2)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 await ticks(10)
 check(audio_created == 0, "Scene restart creates no audio source")
 print("RESULT|MELEE_NO_AUDIO|passed=%d|failed=%d|audio_created=%d|accepted_events=%d" % [passed,failed,audio_created,accepted_events])
 quit(1 if failed else 0)
