extends "res://tests/test_normal_sortie.gd"

func capture(out: String, tag: String) -> void:
 if DisplayServer.get_name() == "headless": return
 RenderingServer.force_draw()
 var shot := root.get_texture().get_image()
 check(not shot.is_empty() and shot.get_size()==root.size and shot.save_png(out+"/"+tag+".png")==OK, "saved real game "+tag)

func run() -> void:
 var args := OS.get_cmdline_user_args()
 var compact := "--compact" in args
 var out := ""
 for arg in args:
  if arg.begins_with("--evidence="): out = arg.trim_prefix("--evidence=")
 if out.is_empty(): quit(2); return
 root.size = Vector2i(1280,800 if "--800p" in args else 720)
 if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
 change_scene_to_file(MENU)
 if not check(await wait_scene(MENU), "front menu mounted"): quit(1); return
 campaign = root.get_node("ArcCampaign")
 if not await deploy(): quit(1); return
 var inv: Control = mission.get_node("HUD")._inventory
 await tap_key(KEY_TAB)
 check(await click(inv.armor_slots.chest), "clicked empty chest slot")
 var empty: String = inv.selected_info.text
 check(inv.visible and inv.armor_drop.disabled and empty.contains("未装备"), "empty state and disabled Drop")
 check(empty.contains("拾取时自动穿戴") and not empty.contains("按住 E") if compact else empty.contains("按住 E"), "pickup copy")
 capture(out,"empty")
 await tap_key(KEY_TAB)
 check(not inv.visible and player.input_enabled, "Backpack close restored controls")
 if not await move_to(Vector3(24,0,42), "Pine chest armor", 0.23): quit(1); return
 var prompt: Dictionary = mission.get_ui_state()
 check(prompt.get("interaction_id")=="armor_0" and prompt.get("interaction_tap") and prompt.get("interaction_ready"), "real TAP armor prompt", {"id":prompt.get("interaction_id")})
 var takes: Array[String] = []
 mission.interaction_committed.connect(func(id: String): takes.append(id))
 push_key(KEY_E,true)
 await ticks(1)
 push_key(KEY_E,false)
 await ticks(3)
 check(takes==["armor_0"] and mission.armor.equipped and mission.armor.durability==180, "one E tap equips full chest armor", {"takes":takes})
 await tap_key(KEY_TAB)
 check(await click(inv.armor_slots.chest), "clicked equipped chest slot")
 var equipped: String = inv.selected_info.text
 check(inv.visible and not inv.armor_drop.disabled and equipped.contains("已装备") and equipped.contains("180 / 180") and equipped.contains("40.0%"), "equipped state, durability and protection retained")
 check(equipped.get_slice("\n",2).begins_with("跌落减伤：") if compact else equipped.contains("全套当前跌落减伤"),"fall-only protection details")
 capture(out,"equipped")
 await tap_key(KEY_TAB)
 check(not inv.visible and player.input_enabled and mission.armor.equipped and mission.armor.durability==180,"return to same armored sortie")
 var f := FileAccess.open(out+"/result.json",FileAccess.WRITE)
 if f==null: quit(2); return
 f.store_string(JSON.stringify({"checks":evidence,"failures":failures,"empty":empty,"equipped":equipped},"  "))
 f.close()
 quit(0 if failures.is_empty() else 1)
