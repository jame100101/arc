extends "res://tools/dual_sword_clearance_export.gd"
## Actual 60-Hz route regression, using the complete runtime modifier chain.
## Run with --clips=crouch_idle,crouch_walk. Geometry is checked separately by
## dual_sword_clearance_analyze.py; continuity/marker equality cannot replace it.
var failures: Array[String] = []
var previous: Dictionary = {}
var peak: Dictionary = {}
var starts: Dictionary = {}
var spans: Dictionary = {}
var checked_frames := 0
var scheduled_enabled_frames := 0
var prepared_clips: Dictionary = {}
var warmup_updates: Dictionary = {}
func run():
 await super.run()
 if checked_frames != scheduled_enabled_frames:
  failures.append("Scheduled lane coverage incomplete: " + str(checked_frames) + "/" + str(scheduled_enabled_frames))
 if scheduled_enabled_frames < 596:
  failures.append("Scheduled lane coverage is below the prior 596-frame minimum")
 for key in spans:
  if float(spans[key]) < 0.5: failures.append("Cut too short: " + key)
 if spans.size() != 8: failures.append("Expected eight complete mirrored A/B crouch cuts")
 print("DUAL_LANE_CONTINUITY|frames=",checked_frames,"|scheduled_enabled_frames=",scheduled_enabled_frames,"|warmup_updates=",JSON.stringify(warmup_updates),"|max_steps=",JSON.stringify(peak),"|spans=",JSON.stringify(spans),"|failures=",JSON.stringify(failures))
 quit(1 if failures.size() else 0)
func advance_pose(phase:String,p:float,combo:int,enabled:bool):
 if enabled and clip.begins_with("crouch"):
  scheduled_enabled_frames += 1
  if not prepared_clips.has(clip):
   # Preparation uses real modifier updates and the public acquisition gate.
   # These idle warmup updates are not scheduled lane-coverage samples.
   var ready := false
   var updates := 0
   for i in 240:
    await super.advance_pose("idle",0.0,0,true)
    updates += 1
    if model.melee_pose.is_dual_combat_ready():
     ready = true
     break
   prepared_clips[clip] = true
   warmup_updates[clip] = updates
   previous.clear()
   if not ready:
    failures.append("Actual dual acquisition did not complete within 240 warmup updates: " + clip)
 await super.advance_pose(phase,p,combo,enabled)
 var pose = model.melee_pose
 var settled: bool = enabled and pose.carry_mode == "combat" and pose._transition >= 1.0
 if not clip.begins_with("crouch") or not settled:
  previous.clear()
  return
 checked_frames += 1
 for side in ["r", "l"]:
  var visual:Node3D = pose.weapon if side == "r" else pose.off_weapon
  var hand:Transform3D = model._final_pose[model.skeleton.find_bone("hand_" + side)]
  var elbow:Transform3D = model._final_pose[model.skeleton.find_bone("lowerarm_" + side)]
  var index := model.skeleton.get_bone_rest(model.skeleton.find_bone("index_01_" + side)).origin
  var pinky := model.skeleton.get_bone_rest(model.skeleton.find_bone("pinky_01_" + side)).origin
  var across := (index - pinky).normalized()
  var along := ((index + pinky) * 0.5).slide(across).normalized()
  var out := along.cross(across).normalized() * (-1.0 if side == "l" else 1.0)
  var actual_palm := hand * (along * 0.087 - out * 0.025)
  if actual_palm.distance_to(visual.transform.origin) > 0.003: failures.append("Detached " + side + " palm")
  if visual.basis.determinant() < 0.999: failures.append("Invalid " + side + " sword frame")
  for item in [["hilt",visual.transform.origin],["wrist",hand.origin],["elbow",elbow.origin]]:
   var key:String = clip + ":" + side + ":" + item[0]
   if previous.has(key):
    var step:float = item[1].distance_to(previous[key])
    peak[key] = maxf(float(peak.get(key,0.0)), step)
    if step > 0.075: failures.append("Excessive 60-Hz step: " + key + " " + str(step))
   previous[key] = item[1]
  if phase == "attack" and side == ("r" if combo%2 == 0 else "l"):
   var key:String = clip + ":" + str(combo)
   if p == 0.0: starts[key] = pose.get_weapon_tip_world(side)
   if p == 1.0: spans[key] = pose.get_weapon_tip_world(side).distance_to(starts[key])
