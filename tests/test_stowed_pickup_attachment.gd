extends SceneTree
var m
func _initialize():run.call_deferred()
func tick(n:int):
 for i in n:await physics_frame;await process_frame
func run():
 m=load('res://scenes/field_run.tscn').instantiate();root.add_child(m);current_scene=m
 await tick(45);m.set_physics_process(false)
 var pc=m.player;var am=pc.get_node('Model');var sk=am.skeleton;var pose=m.firearm.pose
 pc.teleport(Vector3(0,.04,12),0.0);await tick(30)
 if not m.firearm.pickup_from(m.firearm.targets[0]) or not m.firearm.equip():quit(3);return
 await tick(45);m.firearm.unequip();await tick(100)
 pc.teleport(Vector3(-2,.04,14.65),PI);var rig=pc.get_node('CameraRig');rig.yaw=PI;rig.pitch=-0.14;root.size=Vector2i(960,640);await tick(20)
 var max_error:=0.0;var max_angle:=0.0;var max_basis:=0.0;var pickup_seen:=false;var rows=[]
 var render:=DisplayServer.get_name()!='headless'
 if render:DirAccess.make_dir_recursive_absolute('res://.audit/stowed-pickup-fixed')
 for i in 180:
  m.advance_mission(1.0/60.0,i<115)
  await tick(1)
  var b:int=sk.find_bone('spine_03')
  var expected:Transform3D=am._final_pose[b]*sk.get_bone_global_rest(b).affine_inverse()*pose.Stow.dock()
  var error:float=pose.weapon.transform.origin.distance_to(expected.origin)
  var angle:float=pose.weapon.transform.basis.get_rotation_quaternion().angle_to(expected.basis.get_rotation_quaternion())
  var basis_error:float=maxf((pose.weapon.transform.basis.x-expected.basis.x).length(),maxf((pose.weapon.transform.basis.y-expected.basis.y).length(),(pose.weapon.transform.basis.z-expected.basis.z).length()))
  max_basis=maxf(max_basis,basis_error)
  max_error=maxf(max_error,error);max_angle=maxf(max_angle,angle)
  pickup_seen=pickup_seen or am.pickup_motion.is_busy()
  rows.append({'frame':i,'error':error,'angle':angle,'pickup_mode':am.pickup_motion.mode})
  if render and i%2==0:
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png('res://.audit/stowed-pickup-fixed/f%03d.png'%(i/2))
 var acquired:bool=m.melee._find('sword')>=0
 var result={'samples':180,'max_position_error_m':max_error,'max_rotation_error_rad':max_angle,'max_basis_column_error':max_basis,'pickup_seen':pickup_seen,'sword_acquired':acquired,'back_stowed':pose.back_stowed,'samples_detail':rows}
 FileAccess.open('res://.audit/stowed-pickup-result.json',FileAccess.WRITE).store_string(JSON.stringify(result))
 print('ATTACHMENT ',JSON.stringify({'max_position_error_m':max_error,'max_rotation_error_rad':max_angle,'max_basis_column_error':max_basis,'pickup_seen':pickup_seen,'sword_acquired':acquired,'back_stowed':pose.back_stowed}))
 quit(0 if max_error<0.0001 and max_basis<0.00001 and pickup_seen and acquired and pose.back_stowed else 1)
