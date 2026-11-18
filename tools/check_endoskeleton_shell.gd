extends SceneTree
func _initialize():run.call_deferred()
func run():
 var pc=load('res://scenes/player.tscn').instantiate();root.add_child(pc)
 for i in 5:await process_frame
 var sk=pc.get_node('Model').skeleton
 var robot=sk.get_node('RobotShell')
 for b in ['pelvis','spine_01','spine_03','neck_01','Head','hand_l','middle_01_l','foot_l']:
  print('REST ',b,' ',sk.get_bone_global_rest(sk.find_bone(b)).origin)
 print('ROBOT bones=',sk.get_bone_count(),' parts=',robot.parts.size(),' hidden=',robot.hidden_source_count)
 var valid:bool=robot.hidden_source_count>0 and robot.parts.size()>=40 and sk.get_bone_count()==65
 for part in robot.parts:
  if not part.node.transform.is_finite():valid=false
 print('ROBOT_VALID ',valid);quit(0 if valid else 1)
