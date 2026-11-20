extends SceneTree
var failed:=0
var passed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failed+=1
 print(('PASS|' if ok else 'FAIL|')+label)
func run():
 var pc=load('res://scenes/player.tscn').instantiate();root.add_child(pc)
 for i in 10:await physics_frame;await process_frame
 var am=pc.get_node('Model');var pose=am.firearm_pose;var sk=am.skeleton
 pose.equipped=true;pose._update_pockets();pose._update_stow_harness(sk)
 var pocket:Transform3D=pose._pocket_pose(0)
 check(sk.get_bone_count()==65,'original 65 bones retained')
 check(is_equal_approx(pose.belt_segments[0].scale.y,0.022),'mechanical belt narrowed')
 check(is_equal_approx(pose.stow_harness[0].scale.x,0.018),'mechanical chest webbing narrowed')
 var pelvis=sk.find_bone('pelvis');var motion=sk.get_bone_global_pose(pelvis)*sk.get_bone_global_rest(pelvis).affine_inverse()
 var local=motion.affine_inverse()*pose.belt_segments[0].position
 check(absf(local.y-1.015)<0.00001,'belt on iliac casting height')
 var robot=sk.get_node('RobotShell');var surfaces:=0;var satin_ok:=true
 for p in robot.parts:
  for surface in p.node.mesh.get_surface_count():
   var mat=p.node.get_active_material(surface)
   if mat is StandardMaterial3D:
    surfaces+=1
    satin_ok=satin_ok and mat.roughness>=0.4999 and mat.metallic<=0.7501
 check(surfaces>0 and satin_ok,'all mechanical surfaces have satin finish')
 OS.set_environment('ARC_HUMAN_APPEARANCE','1');pose._update_pockets();pose._update_stow_harness(sk)
 check(is_equal_approx(pose.belt_segments[0].scale.y,0.045),'human belt dimensions preserved')
 check(is_equal_approx(pose.stow_harness[0].scale.x,0.04),'human harness dimensions preserved')
 check(pose._pocket_pose(0).is_equal_approx(pocket),'pocket/reload target unchanged by appearance')
 OS.set_environment('ARC_HUMAN_APPEARANCE','');print('RESULT ',passed,' passed ',failed,' failed');quit(1 if failed else 0)
