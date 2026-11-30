extends SceneTree
## Teleport only arranges a known real pickup in reach; not route traversal evidence.
var mission: Node3D
var hud: Node
var checks := 0
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, title: String):
 checks += 1
 if not ok: failures += 1
 print(("PASS|" if ok else "FAIL|") + title)
func frames(n := 3):
 for i in n:
  await physics_frame
  await process_frame
func interact(down: bool, pad: bool):
 var event: InputEvent
 if pad:
  event = InputEventJoypadButton.new()
  event.button_index = JOY_BUTTON_X
 else:
  event = InputEventKey.new()
  event.keycode = KEY_E
  event.physical_keycode = KEY_E
 event.pressed = down
 Input.parse_input_event(event)
 await process_frame
func scenario(pad: bool):
 var label := "Pad X" if pad else "Keyboard E"
 hud._open_menu("pause")
 await interact(true, pad)
 check(Input.is_action_pressed("interact"), label + " held inside pause")
 hud._restart()
 check(mission._require_interact_release, label + " restart preserves release latch")
 mission.player.teleport(Vector3(-5.3, 0, 5.5), 0.0)
 await frames(20)
 check(mission.get_ui_state().interaction_ready, label + " real target in reach")
 check(mission._hold == 0.0 and mission.cargo == 0, label + " held menu input cannot advance pickup")
 await interact(false, pad)
 await frames(3)
 check(not mission._require_interact_release and mission._hold == 0.0, label + " release clears latch without progress")
 await interact(true, pad)
 await frames(12)
 check(mission._hold == 0.0 and mission.cargo == 1, label + " fresh press collects exactly one supply")
 await interact(false, pad)
 await frames(2)
func run():
 mission = load("res://scenes/field_run.tscn").instantiate()
 root.add_child(mission)
 current_scene = mission
 hud = mission.get_node("HUD")
 await frames(12)
 await scenario(false)
 await scenario(true)
 mission.restart_run()
 check(not mission._require_interact_release, "No held input does not create a spurious latch")
 print("RESTART_RELEASE_RESULT|checks=%d|failures=%d" % [checks, failures])
 mission.queue_free()
 await process_frame
 quit(1 if failures else 0)
