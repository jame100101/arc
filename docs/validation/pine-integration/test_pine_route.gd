extends SceneTree
var mission:Node3D
var player:CharacterBody3D
var failures:Array[String]=[]
var evidence:Array=[]
func _initialize():run.call_deferred()
func tick(n:=1):
 for i in n:await physics_frame;await process_frame
func release():
 for action in ["move_left","move_right","move_forward","move_back"]:Input.action_release(action)
func steer(goal:Vector3):
 release();var d=goal-player.global_position;d.y=0;d=d.normalized().rotated(Vector3.UP,-player.get_camera_yaw())
 if absf(d.x)>.03:Input.action_press("move_right" if d.x>0 else "move_left",absf(d.x))
 if absf(d.z)>.03:Input.action_press("move_back" if d.z>0 else "move_forward",absf(d.z))
func walk(goal:Vector3,label:String)->bool:
 for i in 700:
  if Vector2(player.position.x-goal.x,player.position.z-goal.z).length()<.25:
   release();await tick(8);evidence.append({"walk":label,"position":str(player.position),"ticks":i});return true
  steer(goal);await tick()
 release();failures.append("walk "+label+" stuck "+str(player.position));return false
func pickup(id:String,goal:Vector3)->bool:
 if not await walk(goal,id):return false
 var nearest=mission._nearest_target()
 if nearest.get("id","")!=id:
  failures.append("wrong target "+id+" got "+str(nearest.get("id","")));return false
 Input.action_press("interact");await tick(80);Input.action_release("interact");await tick(5)
 evidence.append({"pickup":id,"cargo":mission.cargo,"battery":mission.battery,"powered":mission.powered});return true
func run():
 mission=load("res://scenes/maps/pine_forest.tscn").instantiate();root.add_child(mission);current_scene=mission;player=mission.player
 await tick(25)
 if not mission.ready_for_play:failures.append("not ready "+str(mission.placement_errors))
 else:
  var console=mission._targets.filter(func(t):return t.id=="console")[0]
  if mission._can_use(console):failures.append("console allowed before supplies")
  await pickup("supply_a",Vector3(17.7,0,34))
  await pickup("battery",Vector3(17.2,0,31))
  await pickup("supply_b",Vector3(17.8,0,27.7))
  await pickup("console",Vector3(21.4,0,19.5))
  await walk(mission.EXIT_CENTER,"exit")
  await tick(100)
  if mission.completed or mission.extraction<=0:failures.append("extraction timing early/absent")
  await walk(Vector3(21.4,0,20.0),"leave exit")
  if mission.extraction!=0:failures.append("extraction did not cancel")
  await walk(mission.EXIT_CENTER,"return exit")
  await tick(250)
  if not mission.completed:failures.append("extraction incomplete")
  var hud=mission.get_node("HUD")
  hud._open_menu("pause");await tick(3)
  if not paused or player.input_enabled:failures.append("pause not isolated")
  hud._open_menu("");await tick(3)
  if paused or not player.input_enabled:failures.append("resume not restored")
  if not hud._instruments.map_ready:failures.append("no circular live minimap")
  if not mission.armor.feedback.is_connected(hud._on_vitals_feedback):failures.append("armor feedback not bound")
  Input.action_press("interact")
  mission.restart_run();await tick(15)
  if not mission._require_interact_release:failures.append("restart lacks release latch")
  Input.action_release("interact");await tick(3)
  if mission.cargo!=0 or mission.completed or player.global_position.distance_to(mission.spawn_point)>.25:failures.append("restart mismatch")
 print("PINE_ROUTE|",JSON.stringify({"failures":failures,"evidence":evidence,"mode":"headless original controller synthetic inputs, no route teleports"}))
 mission.queue_free();await tick(5);quit(1 if failures.size() else 0)
