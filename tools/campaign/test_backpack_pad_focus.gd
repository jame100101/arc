extends "res://tests/test_normal_sortie.gd"
const PAD_DIR := {SIDE_LEFT: JOY_BUTTON_DPAD_LEFT, SIDE_TOP: JOY_BUTTON_DPAD_UP, SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT, SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN}
var prior_graph: Array = []
var action_steps: Array = []
var windowed := false

func pad(code: JoyButton) -> void:
 for down in [true,false]:
  var e := InputEventJoypadButton.new()
  e.button_index=code
  e.pressed=down
  Input.parse_input_event(e)
  Input.flush_buffered_events()
  await ticks(2)

func route(goal: Control, bag: Control) -> Dictionary:
 var start := root.gui_get_focus_owner()
 if not is_instance_valid(start): return {}
 var seen := {start: []}
 var queue: Array[Control]=[start]
 while not queue.is_empty():
  var node: Control = queue.pop_front()
  if node==goal: return {"steps":seen[node]}
  for side in PAD_DIR:
   var next := node.find_valid_focus_neighbor(side)
   if not is_instance_valid(next) or seen.has(next) or not bag.is_ancestor_of(next): continue
   seen[next]=seen[node]+[PAD_DIR[side]]
   queue.append(next)
 return {}

func navigate(goal: Control, bag: Control, label: String) -> bool:
 var found := route(goal,bag)
 if not check(found.has("steps"), "D-pad route to "+label): return false
 for step: JoyButton in found.steps:
  await pad(step)
 return check(root.gui_get_focus_owner()==goal,"D-pad reached "+label,{"steps":found.steps})

func run() -> void:
 windowed=DisplayServer.get_name()!="headless"
 var args := OS.get_cmdline_user_args()
 var short := "--short" in args
 root.size=Vector2i(1280,800) if "--800p" in args else Vector2i(1280,720)
 if windowed: RenderingServer.render_loop_enabled=false
 change_scene_to_file(MENU)
 if not check(await wait_scene(MENU),"normal menu"): finish_focus(); return
 campaign=root.get_node("ArcCampaign")
 if not await deploy(): finish_focus(); return
 await frames(25)
 var gun: Node=mission.firearm
 await tap_key(KEY_E)
 await tap_key(KEY_5)
 if not check(gun.owns_rifle() and gun.equipped,"E pickup and 5 equip regular rifle"): finish_focus(); return
 var ammo := Vector2i(gun.ammo,gun.reserve)
 var p := snapshot()
 var path := "user://arc_campaign_v1.json"
 var a := FileAccess.get_sha256(path)
 var b := FileAccess.get_sha256(path+".bak")
 var hud := mission.get_node("HUD")
 var bag: Control = hud._inventory
 await pad(JOY_BUTTON_BACK)
 if not check(paused and bag.visible and hud._using_pad, "View opens real inventory"): finish_focus(); return
 var main: Button=bag.weapon_slots.main
 var off: Button=bag.weapon_slots.off
 var action: Button=bag.weapon_action
 var armor: Button=bag.armor_slots.chest
 if not await navigate(off,bag,"empty off hand"): finish_focus(); return
 await pad(JOY_BUTTON_A)
 check(action.visible and action.disabled and off.focus_neighbor_right.is_empty() and action.focus_neighbor_left.is_empty(),"empty slot has disabled action and default focus")
 if not await navigate(armor,bag,"chest armor after empty slot"): finish_focus(); return
 await pad(JOY_BUTTON_A)
 check(bag.armor_drop.visible and not action.visible and str(bag.selected_armor_slot)=="chest","armor navigation unchanged")
 if not await navigate(main,bag,"occupied main hand"): finish_focus(); return
 check(main.focus_neighbor_right.is_empty(),"occupied but not selected retains default focus")
 await pad(JOY_BUTTON_A)
 if not check(root.gui_get_focus_owner()==main and action.visible and not action.disabled and gun.equipped and not gun.holstering, "first A selects only"): finish_focus(); return
 var found := route(action,bag)
 if not check(found.has("steps"), "existing Stow reachable"): finish_focus(); return
 action_steps=found.steps
 check(action_steps==[JOY_BUTTON_DPAD_RIGHT] if short else action_steps.size()>1,"expected route length",{"steps":action_steps})
 if not await navigate(action,bag,"visible Stow action"): finish_focus(); return
 if short:
  await pad(JOY_BUTTON_DPAD_LEFT)
  check(root.gui_get_focus_owner()==main and gun.equipped and not gun.holstering,"left returns to selected hand without stow")
  await pad(JOY_BUTTON_DPAD_RIGHT)
  check(root.gui_get_focus_owner()==action and gun.equipped and not gun.holstering,"right returns to action without stow")
 if windowed:
  RenderingServer.force_draw()
  var shot := root.get_texture().get_image()
  check(not shot.is_empty() and shot.get_size()==root.size and shot.save_png(output.get_basename()+".png")==OK,"real focused-action image")
 var requested := [0]
 bag.weapon_stow_requested.connect(func(_hand: String): requested[0]+=1)
 await pad(JOY_BUTTON_A)
 check(requested[0]==1 and (not gun.equipped or gun.holstering),"deliberate second A requests stow once")
 await pad(JOY_BUTTON_B)
 await ticks(85)
 check(not paused and not bag.visible and player.input_enabled and gun.owns_rifle() and not gun.equipped and not gun.holstering and ammo==Vector2i(gun.ammo,gun.reserve),"B resumes and actual ammo/ownership preserved")
 check(p==snapshot() and a==FileAccess.get_sha256(path) and b==FileAccess.get_sha256(path+".bak"),"same save and active sortie")
 finish_focus()

func finish_focus() -> void:
 var f := FileAccess.open(output,FileAccess.WRITE)
 if f==null: quit(2); return
 f.store_string(JSON.stringify({"checks":evidence.size(),"failures":failures,"steps":action_steps,"renderer":DisplayServer.get_name(),"resolution":str(root.size)}, "  "))
 f.close()
 quit(0 if failures.is_empty() else 1)
