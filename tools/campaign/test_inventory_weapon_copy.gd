extends "res://tests/test_normal_sortie.gd"

func run() -> void:
 var args := OS.get_cmdline_user_args()
 var windowed := DisplayServer.get_name() != "headless"
 var out := ""
 for arg in args:
  if arg.begins_with("--evidence="): out = arg.trim_prefix("--evidence=")
 if out.is_empty(): quit(2); return
 root.size = Vector2i(1280,720) if not "--800p" in args else Vector2i(1280,800)
 if windowed: RenderingServer.render_loop_enabled = false
 change_scene_to_file(MENU)
 if not check(await wait_scene(MENU), "front menu mounted"): quit(1); return
 campaign = root.get_node("ArcCampaign")
 if not await deploy(): quit(1); return
 await frames(25)
 var gun: Node = mission.firearm
 await tap_key(KEY_E)
 await tap_key(KEY_5)
 if not check(gun.owns_rifle() and gun.equipped, "ordinary E pickup and 5 equipped"): quit(1); return
 var ammo := Vector2i(gun.ammo,gun.reserve)
 await tap_key(KEY_TAB)
 var inv: Control = mission.get_node("HUD")._inventory
 if not check(inv.visible, "Tab opened actual Backpack"): quit(1); return
 if not check(await click(inv.weapon_slots.main), "clicked equipped Main slot"): quit(1); return
 var label: Label = inv.selected_info
 var count := label.text.count("左键射击")
 var expected := 1 if "--compact" in args else 2
 check(count == expected, "shooting controls frequency", {"expected":expected,"actual":count})
 check(label.text.contains("右键瞄准") and label.text.contains("R 换弹") and label.text.contains("双击 / 右键") and label.text.contains("拖放") and label.text.contains("2 × 4") and label.text.contains("已装备"), "controls, size and state preserved")
 check(label.text.contains("切换武器不补弹") if expected==1 else label.text.contains("弹药不随装备切换补充"),"no-refill rule retained")
 if windowed:
  RenderingServer.force_draw()
  var shot := root.get_texture().get_image()
  check(not shot.is_empty() and shot.get_size()==root.size and shot.save_png(out.get_basename()+".png")==OK,"actual window saved")
 var result := {"text":label.text,"bounds":[label.position.x,label.position.y,label.size.x,label.size.y],"lines":label.get_line_count(),"panel":[root.size.x,root.size.y]}
 await tap_key(KEY_TAB)
 check(not inv.visible and player.input_enabled,"Tab closes and returns controls")
 check(gun.equipped and ammo==Vector2i(gun.ammo,gun.reserve),"equip and ammunition unchanged")
 result["failures"]=failures
 result["checks"]=evidence.size()
 var f := FileAccess.open(out,FileAccess.WRITE)
 if f==null: quit(2); return
 f.store_string(JSON.stringify(result,"  "))
 f.close()
 quit(0 if failures.is_empty() else 1)
