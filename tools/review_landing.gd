extends "res://tools/showcase.gd"
var samples: Array = []
var recording := false
var take_frame := 0
func frames(sec: float) -> void:
 for i in maxi(1, int(round(sec * 30.0))):
  _apply_move()
  await process_frame
  anim.visible = true
  await RenderingServer.frame_post_draw
  if recording:
   var b := {}
   for bone in ["pelvis", "Head", "foot_l", "foot_r", "ball_l", "ball_r"]:
    var p: Vector3 = anim.get_final_bone_world(bone)
    b[bone] = [p.x,p.y,p.z]
   samples.append({"frame":take_frame,"state":pc.get_state_name(),"bones":b,"vy":pc.velocity.y,"ik":anim.foot_ik.weight,"render_y":pc.get_global_transform_interpolated().origin.y,"physics_y":pc.position.y})
   if take_frame in range(37,46): root.get_texture().get_image().save_png(shots_dir+"/f%02d.png" % take_frame)
   take_frame += 1
func _run() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--hz="): Engine.physics_ticks_per_second = int(arg.trim_prefix("--hz="))
 main.get_node("HUD").visible = false
 await place(Vector3(L.VAULT_X,0.02,L.VAULT_Z+2),0)
 icam_on = false
 icam.position = Vector3(L.VAULT_X+7.0,2.8,L.VAULT_Z-1.4)
 icam.look_at(Vector3(L.VAULT_X,1,L.VAULT_Z-1.4))
 icam.make_current()
 recording = true
 move_world = Vector3.FORWARD
 await frames(0.4)
 Input.action_press("jump")
 await frames(1.0/30.0)
 Input.action_release("jump")
 await frames(1.1)
 release_all()
 await frames(0.4)
 FileAccess.open(shots_dir+"/landing.json",FileAccess.WRITE).store_string(JSON.stringify(samples))
 root.get_texture().get_image().save_png(shots_dir+"/final.png")
 quit()
