extends "res://tests/test_normal_sortie.gd"
const Stow = preload("res://scripts/player/rifle_stow_motion.gd")
var samples: Dictionary = {}
const VIEW := Vector2i(1280, 720)
var still_directory := ""
var still_marks: Array[Dictionary] = []
var _previous_image: Image
const BODY_BONES := ["pelvis", "spine_03", "Head", "foot_l", "foot_r"]

# Report ordinary process-phase values, not precision final-frame docking.
# These are measured offsets from the live pre-stow body, not allowed maxima.
func _posture_baseline(sk: Skeleton3D) -> Dictionary:
 var controls: Dictionary = {}
 for name in BODY_BONES:
  var id := sk.find_bone(name)
  if id >= 0:
   controls[name] = sk.get_bone_global_pose(id)
 return controls

func _posture_sample(sk: Skeleton3D, body: Dictionary, maxima: Dictionary) -> void:
 for name in body.keys():
  var a: Transform3D = body[name]
  var b := sk.get_bone_global_pose(sk.find_bone(name))
  var d: Dictionary = maxima.get(name, {"position_m":0.0,"rotation_deg":0.0})
  d["position_m"] = maxf(d.position_m, a.origin.distance_to(b.origin))
  d["rotation_deg"] = maxf(d.rotation_deg, rad_to_deg(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion())))
  maxima[name] = d

func _initialize() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--still-dir="): still_directory = arg.trim_prefix("--still-dir=")
 super._initialize()

func _still(phase: String, part: String, row: Dictionary) -> bool:
 if not check(row.visible and (row.equipped and not row.back if part != "04-release" else (not row.equipped and row.back)),
  phase + " expected live state at " + part, row): return false
 var mark: Dictionary = row.duplicate(true)
 mark["phase"] = phase
 mark["part"] = part
 mark["engine_process_frame"] = Engine.get_process_frames()
 mark["rendered"] = false
 still_marks.append(mark)
 if still_directory.is_empty(): return true
 var name := phase + "-" + part + ".png"
 print("STOW_STILL|begin|", name, "|", JSON.stringify(mark))
 var start := Time.get_ticks_msec()
 # This is the only graphical frame advancement; no SceneTree await or
 # stow-time/sample rewrite between the observed pose and the native readback.
 RenderingServer.force_draw()
 RenderingServer.force_sync()
 var shot: Image = root.get_texture().get_image()
 if not check(Engine.get_physics_frames() == int(row.frame) and Engine.get_process_frames() == int(mark.engine_process_frame)
  and shot != null and not shot.is_empty() and shot.get_size() == VIEW,
  "native unchanged simulation frame " + name):
  return false
 var sample := shot.get_region(Rect2i(192, 125, 850, 500))
 sample.resize(64, 40, Image.INTERPOLATE_BILINEAR)
 var low := 1.0
 var high := 0.0
 var separation := 0.0
 for y in sample.get_height():
  for x in sample.get_width():
   var c := sample.get_pixel(x,y)
   low = minf(low, c.get_luminance())
   high = maxf(high, c.get_luminance())
   if _previous_image != null:
    var p := _previous_image.get_pixel(x,y)
    separation += absf(c.r-p.r) + absf(c.g-p.g) + absf(c.b-p.b)
 if _previous_image != null: separation /= sample.get_width() * sample.get_height() * 3.0
 if not check(high - low >= 0.08 and (_previous_image == null or separation > 0.001),
  "nonblank and changing native interior " + name, {"range":high-low, "delta":separation}):
  return false
 _previous_image = sample
 if not check(shot.save_png(still_directory.path_join(name)) == OK, "saved native still " + name): return false
 mark["rendered"] = true
 mark["file"] = name
 mark["wall_ms"] = Time.get_ticks_msec() - start
 print("STOW_STILL|done|", name, "|", mark["wall_ms"])
 return true

func _sample(gun: Node, sk: Skeleton3D) -> Dictionary:
 var weapon: Node3D = gun.pose.weapon
 var chest := sk.get_bone_global_pose(sk.find_bone("spine_03")) * sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse()
 var local := chest.affine_inverse() * weapon.transform
 return {"t":gun.holster_time, "frame": Engine.get_physics_frames(), "active":gun.holstering,
  "visible":weapon.is_visible_in_tree(), "equipped":gun.equipped, "back":gun.pose.back_stowed,
  "x":local.origin.x,"y":local.origin.y,"z":local.origin.z,"dock_error":local.origin.distance_to(Stow.dock().origin),
  "grip_error":gun.pose.stow_debug.get("right_grip_error", -1.0), "reach_error":gun.pose.stow_debug.get("reach_error", -1.0)}

func _stow(gun: Node, sk: Skeleton3D, phase: String) -> bool:
 var rows: Array[Dictionary] = []
 var ons := player.global_position
 var initial := _sample(gun, sk)
 _previous_image = null
 if not _still(phase, "01-hold", initial): return false
 var next_pose := 0
 var body := _posture_baseline(sk)
 var posture_maxima: Dictionary = {}
 var root_max := 0.0
 var measured := 0
 var ammo: int = gun.ammo
 var shots: int = gun.shots_fired
 push_key(KEY_F, true)
 for i in 110:
  if i == 1: push_key(KEY_F, false)
  await ticks()
  var row := _sample(gun, sk)
  rows.append(row)
  if row.active:
   _posture_sample(sk, body, posture_maxima)
   root_max = maxf(root_max, ons.distance_to(player.global_position))
   measured += 1
  if next_pose == 0 and row.active and row.t >= 0.57:
   if not _still(phase, "02-raise", row): return false
   next_pose = 1
  if next_pose == 1 and row.active and row.t >= 0.78:
   if not _still(phase, "03-behind", row): return false
   next_pose = 2
  if next_pose == 2 and row.back and i >= 87:
   if not _still(phase, "04-release", row): return false
   next_pose = 3
 if not check(next_pose == 3, phase + " selected all four distinct moment states"): return false
 samples[phase] = rows
 samples[phase + "_posture"] = {"root_max_m":root_max,"active_samples":measured,"skeleton_local_maxima":posture_maxima}
 print("STOW_POSTURE|", phase, "|", JSON.stringify(samples[phase + "_posture"]))
 var active := rows.filter(func(r): return r.active)
 if not check(active.size() >= 74 and active.size() <= 80, phase + " real F produces expected 1.3s physics action", {"samples":active.size()}): return false
 var max_grip := 0.0
 var max_reach := 0.0
 var max_y := -INF
 var solver_samples := 0
 var post_dock := 0.0
 var visible := true
 var before_pick := true
 var monotonic := true
 var t := -1.0
 for row in rows:
  visible = visible and row.visible
  if row.active:
   monotonic = monotonic and row.t > t
   t = row.t
   max_y = maxf(max_y, row.y)
   if row.grip_error >= 0.0 and row.reach_error >= 0.0: solver_samples += 1
   max_grip = maxf(max_grip, row.grip_error)
   max_reach = maxf(max_reach, row.reach_error)
   before_pick = before_pick and row.equipped and not row.back
  if row.back: post_dock = maxf(post_dock,row.dock_error)
 if not check(visible and before_pick and monotonic and not rows[-1].active and rows[-1].back and not rows[-1].equipped,
  phase + " uninterrupted visible rifle then dock, no early transfer"): return false
 if not check(max_y > 1.55 and max_y > float(initial.y) + (0.05 if phase == "ads" else 0.12) and rows[-1].z < -0.1 and post_dock < 0.015,
  phase + " actual rifle apex rises, then reaches rear chest dock", {"apex":max_y,"start":initial.y,"rear":rows[-1].z,"dock_error_m":post_dock}): return false
 if not check(solver_samples >= 72 and max_grip < 0.003 and max_reach < 0.003,
  phase + " no solver-reported grip or reach error greater than 3mm", {"solver_samples":solver_samples,"grip_error_m":max_grip,"reach_error_m":max_reach}): return false
 return check(ons.distance_to(player.global_position) < 0.02 and gun.ammo == ammo and gun.shots_fired == shots,
  phase + " standing actor/root and ammo unchanged")

func _route() -> bool:
 if not check(await wait_scene(MENU), "ordinary front menu loaded"): return false
 campaign = root.get_node_or_null("ArcCampaign")
 if not await deploy(): return false
 var own_id := str(snapshot().get("active",{}).get("id",""))
 var gun: Node = mission.firearm
 if not check(not own_id.is_empty() and snapshot().get("active",{}).get("mission_id","") == "pine_recovery" and mission.get_ui_state().get("interaction_id") == "rifle",
  "normal owned Pine M1 sortie shows real rifle at spawn"): return false
 await tap_key(KEY_E)
 if not check(gun.owns_rifle(), "normal E pickup"): return false
 await tap_key(KEY_5)
 await ticks(45)
 if not check(gun.equipped, "normal 5 equip"): return false
 var sk: Skeleton3D = gun.pose.get_skeleton()
 if not await _stow(gun, sk, "hip"): return false
 await tap_key(KEY_5)
 await ticks(35)
 if not check(gun.equipped and not gun.pose.back_stowed, "normal 5 retrieves visible rifle"): return false
 _mouse_edge(MOUSE_BUTTON_RIGHT,true)
 await ticks(45)
 if not check(float(gun.pose.aim_blend) >= 0.95, "normal RMB reaches ADS pose",{"blend":gun.pose.aim_blend}): return false
 if not await _stow(gun, sk, "ads"): return false
 _mouse_edge(MOUSE_BUTTON_RIGHT,false)
 var before := player.global_position
 var finalized: Array[Dictionary] = []
 var event_leading: Callable = func():
  if gun.pose.back_stowed: finalized.append(_sample(gun, sk))
 sk.skeleton_updated.connect(event_leading)
 push_key(KEY_W,true)
 await ticks(25)
 push_key(KEY_W,false)
 await ticks(10)
 sk.skeleton_updated.disconnect(event_leading)
 var generic := _sample(gun,sk)
 samples["moving_final_skeleton"] = finalized
 var max_final_error := 0.0
 var all_visible := true
 for row in finalized:
  max_final_error = maxf(max_final_error,row.dock_error)
  all_visible = all_visible and row.visible and not row.equipped
 return check(player.global_position.distance_to(before) > 0.5 and gun.pose.back_stowed and not gun.equipped
  and all_visible and finalized.size() >= 24 and max_final_error < 0.005 and snapshot().get("active",{}).get("id","") == own_id,
  "ordinary W carries rifle aligned to the final skeleton in the same owned sortie",
  {"motion_m":player.global_position.distance_to(before),"generic_read_error_m":generic.dock_error,
  "final_skeletal_samples":finalized.size(),"final_skeleton_peak_error_m":max_final_error})

func run() -> void:
 root.size = VIEW
 if not still_directory.is_empty():
  if DisplayServer.get_name() == "headless" or not DirAccess.dir_exists_absolute(still_directory):
   check(false, "render mode requires real graphical renderer and existing isolated output directory")
  else:
   RenderingServer.render_loop_enabled = false
 if failures.is_empty():
  change_scene_to_file(MENU)
  await _route()
 _mouse_edge(MOUSE_BUTTON_RIGHT,false)
 if not output.is_empty():
  var f:=FileAccess.open(output, FileAccess.WRITE)
  if f != null:
   f.store_string(JSON.stringify({"steps":evidence,"failures":failures,"samples":samples,"stills":still_marks,"requested_pixels":not still_directory.is_empty()}, "  "))
 print("CAMPAIGN_STOW|", evidence.size(),"|",failures.size())
 quit(int(not failures.is_empty()))
