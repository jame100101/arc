extends SceneTree
## Exact saved geometry witness, rendered by Godot. No motion is generated here.
var model:CharacterAnimator
var data:Dictionary
func _initialize():run.call_deferred()
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func t(a:Array)->Transform3D:return Transform3D(Basis(v(a[0]),v(a[1]),v(a[2])),v(a[3]))
func run():
 var input:="";var out:="/tmp/dual_witness";var ids:Array=[0,18,30];var focus_side:="";var focus:="wrist";var note:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--input="):input=arg.trim_prefix("--input=")
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
  if arg.begins_with("--rows="):ids=Array(arg.trim_prefix("--rows=").split(","))
  if arg.begins_with("--side="):focus_side=arg.trim_prefix("--side=")
  if arg.begins_with("--focus="):focus=arg.trim_prefix("--focus=")
  if arg.begins_with("--note="):note=arg.trim_prefix("--note=")
 data=JSON.parse_string(FileAccess.get_file_as_string(input))
 for source_path in data.source_sha256_at_start:
  if str(source_path).begins_with("scripts/") or str(source_path).begins_with("assets/"):
   assert(FileAccess.get_sha256("res://"+str(source_path))==str(data.source_sha256_at_start[source_path]),"Replay runtime/asset source differs from captured source: "+str(source_path))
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
  var caption:=Label.new();root.add_child(caption);caption.position=pos+Vector2(18,8);caption.text=(["WORLD -Z","WORLD +X","WORLD +Z","HEAD DETAIL A","HEAD DETAIL B"] if focus=="head" else ["WORLD -Z","WORLD +X","WORLD +Z","RIGHT FOREARM / GRIP","LEFT FOREARM / GRIP"])[i];caption.add_theme_font_size_override("font_size",23)
 var label:=Label.new();root.add_child(label);label.position=Vector2(20,12);label.add_theme_font_size_override("font_size",26)
 var badge:=Label.new();root.add_child(badge);badge.position=Vector2(20,55);badge.text="COMBINED "+str(data.source_sha256_at_start["scripts/player/melee_dual_sword_pose.gd"]).left(8)+" | EXACT FINAL-POSE REPLAY | INDEPENDENT REVIEW";badge.add_theme_font_size_override("font_size",24)
 var footer:=Label.new();root.add_child(footer);footer.position=Vector2(20,1445);footer.text="Captured world height + orientation; X/Z centered only. Reference floor y=0. No pose/weapon tuning. Selected views do not prove clearance or natural motion.";footer.add_theme_font_size_override("font_size",22)
 await process_frame
 var results:Array=[]
 for value in ids:
  var index:=int(value);var row:Dictionary=data.rows[index]
  var captured_world:=t(row.get("skeleton_render_transform",row.skeleton_global_transform))
  var replay_world:=captured_world;replay_world.origin.x=0.0;replay_world.origin.z=0.0
  model.skeleton.global_transform=replay_world
  for i in model.skeleton.get_bone_count():
   var parent:int=data.bone_parents[i];var local:=t(row.poses[i])
   if parent>=0:local=t(row.poses[parent]).affine_inverse()*local
   model.skeleton.set_bone_pose(i,local)
  for side in ["r","l"]:
   weapons[side].transform=t(row.weapons[side].transform);weapons[side].visible=row.weapons[side].visible
   var alpha_by_name:Dictionary={}
   for am in row.weapons[side].get("actual_material_alpha",[]):alpha_by_name[str(am.mesh)]=am
   for mesh in weapons[side].find_children("*","MeshInstance3D",true,false):
    if not alpha_by_name.has(str(mesh.name)):continue
    var am:Dictionary=alpha_by_name[str(mesh.name)]
    var material:StandardMaterial3D=mesh.material_override.duplicate()
    material.albedo_color.a=float(am.alpha);material.transparency=int(am.transparency);mesh.material_override=material
  model.skeleton.advance(1.0/60.0)
  await process_frame
  var max_error:=0.0;var max_basis_error:=0.0
  for i in model.skeleton.get_bone_count():
   var actual:=model.skeleton.get_bone_global_pose(i);var expected:=t(row.poses[i]);max_error=maxf(max_error,actual.origin.distance_to(expected.origin))
   for axis in 3:max_basis_error=maxf(max_basis_error,actual.basis[axis].distance_to(expected.basis[axis]))
  assert(max_error<0.00001 and max_basis_error<0.00001,"Exact witness pose must match exported matrices")
  # Frame the complete body and visible weapon endpoints at captured world Y.
  var low:=Vector3(INF,0.0,INF);var high:=Vector3(-INF,0.0,-INF)
  for i in model.skeleton.get_bone_count():
   var point:=model.skeleton.global_transform*t(row.poses[i]).origin
   low=low.min(point);high=high.max(point)
  for side in ["r","l"]:
   if row.weapons[side].visible:
    for marker in ["Base","Tip","GripRight"]:
     var point:=model.skeleton.global_transform*v(row.weapons[side].markers_skeleton_space[marker])
     low=low.min(point);high=high.max(point)
  var body_center:=(low+high)*0.5
  var size:=maxf(2.8,maxf(high.y-low.y+0.5,maxf(high.x-low.x,high.z-low.z)*0.8+0.5))
  for ci in 3:
   cameras[ci].size=size
   cameras[ci].look_at_from_position(body_center+[Vector3(0,0.2,-4),Vector3(4,0.2,0.05),Vector3(0,0.2,4)][ci],body_center)
  for j in 2:
   var side:String=["r","l"][j]
   var hand:=model.skeleton.find_bone("hand_"+side);var lowerarm:=model.skeleton.find_bone("lowerarm_"+side)
   var hp:=t(row.poses[hand]);var lp:=t(row.poses[lowerarm])
   var center:=model.skeleton.global_transform*(hp.origin*0.67+lp.origin*0.33)
   var direction:Vector3=model.skeleton.global_transform.basis*Vector3(1.0 if side=="l" else -1.0,0.30,0.70)
   var view_size:=0.85
   if focus=="head":
    var head:=t(row.poses[model.skeleton.find_bone("Head")])
    center=model.skeleton.global_transform*head.origin
    direction=model.skeleton.global_transform.basis*head.basis*(Vector3(0,0.15,1) if j==0 else Vector3(1,0.15,0.25))
    view_size=0.43
   cameras[3+j].size=view_size;cameras[3+j].look_at_from_position(center+direction.normalized()*3.0,center);cameras[3+j].reset_physics_interpolation()
  label.text="ROW %d | %s | %s | READY %s | R/L VISIBLE %s / %s | LAST EQUIP %s / %s"%[index,str(row.get("action",row.clip)),str(row.get("controller_state",row.phase)),str(row.public_ready),str(row.weapons.r.visible),str(row.weapons.l.visible),str(row.acquisition_state.hands.r.get("phase","?")),str(row.acquisition_state.hands.l.get("phase","?"))]
  for settle in 6:
   footer.position=Vector2(20,1445)
   await process_frame
   await RenderingServer.frame_post_draw
  for weapon_side in ["r","l"]:
   var expected_weapon:=t(row.weapons[weapon_side].transform)
   var actual_weapon:Transform3D=weapons[weapon_side].transform
   assert(actual_weapon.is_equal_approx(expected_weapon),"Actual rendered sword transform must match snapshot")
  var filename:="row_%03d_%s_combined_review.png"%[index,str(row.clip)]
  assert(root.get_texture().get_image().save_png(out+"/"+filename)==OK)
  results.append({"row":index,"image":filename,"max_position_replay_error_m":max_error,"max_basis_axis_replay_error":max_basis_error,"clip":row.clip,"captured_world_y":captured_world.origin.y,"horizontal_center_only":true,"views":["world_minus_z","world_plus_x","world_plus_z","right_forearm_grip","left_forearm_grip"],"source_helper_sha256":data.source_sha256_at_start["scripts/player/melee_dual_sword_pose.gd"],"exact_pose_replay_not_gameplay":true})
 var f:=FileAccess.open(out+"/manifest.json",FileAccess.WRITE);f.store_string(JSON.stringify({"input":input,"replay_script_sha256":FileAccess.get_sha256(get_script().resource_path),"method":"Replay exact exported final bones, both sword transforms and actual skinned mesh/armor in Godot; not gameplay.","frames":results},"  "));f.close()
 print("DUAL_WITNESS_RENDER|",out,"|frames=",results.size());quit()
