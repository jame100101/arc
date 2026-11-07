extends SceneTree
## Exact saved geometry witness, rendered by Godot. No motion is generated here.
var model:CharacterAnimator
var hold_frames:=30
var focus:="neck"
var build:="FROZEN COMBINED SOURCE"
var data:Dictionary
func _initialize():run.call_deferred()
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func t(a:Array)->Transform3D:return Transform3D(Basis(v(a[0]),v(a[1]),v(a[2])),v(a[3]))
func run():
 var input:="";var out:="/tmp/dual_witness";var ids:Array=[0,18,30];var focus_side:="";var note:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--hold-frames="):hold_frames=int(arg.trim_prefix("--hold-frames="))
  if arg.begins_with("--build="):build=arg.trim_prefix("--build=")
  if arg.begins_with("--input="):input=arg.trim_prefix("--input=")
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
  if arg.begins_with("--rows="):ids=Array(arg.trim_prefix("--rows=").split(","))
  if arg.begins_with("--side="):focus_side=arg.trim_prefix("--side=")
  if arg.begins_with("--focus="):focus=arg.trim_prefix("--focus=")
  if arg.begins_with("--note="):note=arg.trim_prefix("--note=")
 data=JSON.parse_string(FileAccess.get_file_as_string(input))
 DirAccess.make_dir_recursive_absolute(out);root.size=Vector2i(2400,1500);root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
 var world:=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();world.add_child(env);env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("17212b");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("c9d7e6");env.environment.ambient_light_energy=0.8
 for angles in [Vector3(-35,-25,0),Vector3(-20,145,0)]:
  var sun:=DirectionalLight3D.new();world.add_child(sun);sun.rotation_degrees=angles;sun.light_energy=1.1;sun.shadow_enabled=true
 model=CharacterAnimator.new();world.add_child(model);model.rotation.y=PI;model.set_process(false);model.anim_tree.active=false;model.anim_player.stop();model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 for node in model.skeleton.get_children():
  if node is SkeletonModifier3D:node.active=false
 for slot in ArmorCatalog.SLOTS:ArmorVisual.create_slot_equipped(model.skeleton,slot)
 var weapons:Dictionary={}
 for side in ["r","l"]:
  var weapon:=MeleeVisual.build("sword");model.skeleton.add_child(weapon);weapons[side]=weapon
 var floor_mesh:=MeshInstance3D.new();world.add_child(floor_mesh);var plane:=PlaneMesh.new();plane.size=Vector2(8,8);floor_mesh.mesh=plane
 var floor_mat:=StandardMaterial3D.new();floor_mat.albedo_color=Color("34434b");floor_mat.roughness=1.0;floor_mesh.material_override=floor_mat
 var cameras:Array[Camera3D]=[]
 var views:=[Vector3(0,1.3,-4),Vector3(4,1.3,0.05),Vector3(0,1.3,4),Vector3.ZERO,Vector3.ZERO]
 for i in 5:
  var pos:=Vector2(i*800,105) if i<3 else Vector2((i-3)*1200,735)
  var size:=Vector2i(800,600) if i<3 else Vector2i(1200,680)
  var panel:=SubViewportContainer.new();root.add_child(panel);panel.position=pos;panel.size=size
  var view:=SubViewport.new();panel.add_child(view);view.size=size;view.world_3d=root.world_3d;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  var camera:=Camera3D.new();view.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.8;camera.far=30
  if i<3:camera.look_at_from_position(views[i],Vector3(0,0.85,0))
  cameras.append(camera)
  var caption:=Label.new();root.add_child(caption);caption.position=pos+Vector2(18,8);caption.text=["WORLD -Z","WORLD +X","WORLD +Z","RESIDUAL DETAIL","HAND / ARM DETAIL"][i];caption.add_theme_font_size_override("font_size",23)
 var label:=Label.new();root.add_child(label);label.position=Vector2(20,12);label.add_theme_font_size_override("font_size",26)
 var badge:=Label.new();root.add_child(badge);badge.position=Vector2(20,55);badge.text="EXACT 60 Hz SOURCE POSE REPLAY | HELD FOR RESIDUAL INSPECTION | NOT GAMEPLAY | "+build;badge.add_theme_font_size_override("font_size",24)
 var footer:=Label.new();root.add_child(footer);footer.position=Vector2(20,1445);footer.text="Captured world height + orientation; X/Z centered only. Reference floor y=0. No pose/weapon tuning. Selected views do not prove clearance or natural motion.";footer.add_theme_font_size_override("font_size",22)
 await process_frame
 var requested_focus:=focus
 var results:Array=[]
 for value in ids:
  var index:=int(value);var row:Dictionary=data.rows[index]
  focus=("neck" if str(row.get("action","")) in ["climb","vault"] else ("right_wrist" if str(row.get("action",""))=="pending_roll" else "back")) if requested_focus=="auto" else requested_focus
  var captured_world:=t(row.get("skeleton_render_transform",row.skeleton_global_transform))
  var replay_world:=captured_world;replay_world.origin.x=0.0;replay_world.origin.z=0.0
  model.skeleton.global_transform=replay_world
  for i in model.skeleton.get_bone_count():
   var parent:int=data.bone_parents[i];var local:=t(row.poses[i])
   if parent>=0:local=t(row.poses[parent]).affine_inverse()*local
   model.skeleton.set_bone_pose(i,local)
  for side in ["r","l"]:
   weapons[side].transform=t(row.weapons[side].transform);weapons[side].visible=row.weapons[side].visible
   var actual_alpha:Array=row.weapons[side].get("actual_material_alpha",[])
   assert(not actual_alpha.is_empty(),"Residual replay must use captured actual material alpha, never assume opacity")
   var material_index:=0
   for mesh in weapons[side].find_children("*","MeshInstance3D",true,false):
    if mesh.material_override is StandardMaterial3D:
     assert(material_index<actual_alpha.size(),"Captured material list must match actual sword geometry")
     var mat:StandardMaterial3D=mesh.material_override.duplicate()
     var entry:Dictionary=actual_alpha[material_index]
     mat.transparency=int(entry.transparency);mat.albedo_color.a=float(entry.alpha)
     mesh.material_override=mat;material_index+=1
   assert(material_index==actual_alpha.size(),"Every captured actual material must be replayed")
  model.skeleton.advance(1.0/60.0)
  await process_frame
  var max_error:=0.0;var max_basis_error:=0.0
  for i in model.skeleton.get_bone_count():
   var actual:=model.skeleton.get_bone_global_pose(i);var expected:=t(row.poses[i]);max_error=maxf(max_error,actual.origin.distance_to(expected.origin))
   for axis in 3:max_basis_error=maxf(max_basis_error,actual.basis[axis].distance_to(expected.basis[axis]))
  assert(max_error<0.00001 and max_basis_error<0.00001,"Exact witness pose must match exported matrices")
  for j in 2:
   var side:String=["r","l"][j]
   var hand:=model.skeleton.find_bone("hand_"+side);var lowerarm:=model.skeleton.find_bone("lowerarm_"+side)
   var hp:=t(row.poses[hand]);var lp:=t(row.poses[lowerarm])
   var center:=model.skeleton.global_transform*(hp.origin*0.67+lp.origin*0.33)
   var direction:Vector3=model.skeleton.global_transform.basis*Vector3(1.0 if side=="l" else -1.0,0.30,0.70)
   cameras[3+j].size=0.85;cameras[3+j].look_at_from_position(center+direction.normalized()*3.0,center);cameras[3+j].reset_physics_interpolation()
  if focus!="right_wrist":
   var detail_bone:int=model.skeleton.find_bone("Head" if focus=="neck" else "spine_03")
   assert(detail_bone>=0,"Residual camera target bone must exist; never use negative array index")
   var center:Vector3=model.skeleton.global_transform*t(row.poses[detail_bone]).origin
   var direction:=Vector3(-0.5,0.20,-1.0) if focus=="neck" else Vector3(0.4,0.15,1.0)
   cameras[3].size=0.48 if focus=="neck" else 0.85
   cameras[3].look_at_from_position(center+direction.normalized()*3.0,center)
  label.text="SOURCE POSE %d | HARNESS FRAME %d | %.6f s | ROW %d %s | %s REVIEW"%[int(row.process_frame),int(row.harness_frame),float(row.time_s),index,str(row.clip).to_upper(),focus.to_upper()]
  footer.text="Original timestamps, actual 65-bone matrices, sword transforms, visibility and material alpha. Each pose held for inspection; not continuous gameplay or zero-clipping proof."
  for settle in maxi(6,hold_frames):
   footer.position=Vector2(20,1445)
   await process_frame
   await RenderingServer.frame_post_draw
  for weapon_side in ["r","l"]:
   var expected_weapon:=t(row.weapons[weapon_side].transform)
   var actual_weapon:Transform3D=weapons[weapon_side].transform
   assert(actual_weapon.is_equal_approx(expected_weapon),"Actual rendered sword transform must match snapshot")
  var filename:="row_%04d_%s_%s_source_%d.png"%[index,str(row.clip),focus,int(row.process_frame)]
  assert(root.get_texture().get_image().save_png(out+"/"+filename)==OK)
  results.append({"row":index,"image":filename,"max_position_replay_error_m":max_error,"max_basis_axis_replay_error":max_basis_error,"clip":row.clip,"captured_world_y":captured_world.origin.y,"horizontal_center_only":true,"views":["world_negative_z","world_positive_x","world_positive_z",("right_forearm_grip" if focus=="right_wrist" else "residual_detail"),"left_forearm_grip"],"source_helper_sha256":data.source_sha256_at_start["scripts/player/melee_dual_sword_pose.gd"],"focus":focus,"source_pose_process_frame":row.process_frame,"source_harness_frame":row.harness_frame,"source_time_s":row.time_s,"held_render_frames":maxi(6,hold_frames),"not_gameplay":true})
 var f:=FileAccess.open(out+"/manifest.json",FileAccess.WRITE);f.store_string(JSON.stringify({"input":input,"method":"Native replay of exact actual-input final 60-Hz bones, both sword transforms, actual material alpha/visibility and skinned mesh/armor. Each pose held for inspection; not gameplay. X/Z centered, original worldY/orientation preserved.","frames":results},"  "));f.close()
 print("DUAL_WITNESS_RENDER|",out,"|frames=",results.size());quit()
