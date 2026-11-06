extends SceneTree
## Staged visual inspection, not proof of pickup. Gameplay proof is in the input movie.
var mission: Node3D
var camera: Camera3D
var label: Label
var out := "res://../frames/fullarmor/details"
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n:
		await process_frame
		await RenderingServer.frame_post_draw
func shot(name_text: String, caption: String, position: Vector3, target: Vector3, field_of_view := 38.0) -> void:
	camera.global_position=position;camera.look_at(target);camera.fov=field_of_view
	label.text=caption+"  |  原生模型检查 / SOFTWARE RENDER"
	await frames(6)
	root.get_texture().get_image().save_png(out+"/"+name_text+".png")
func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(1920,1080)
	mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await frames(30)
	for item in mission.armor.targets:
		if not mission.armor.equipment[item.slot].equipped: mission.armor.equip_from(item)
	mission.get_node("HUD").visible=false
	camera=Camera3D.new();mission.add_child(camera);camera.current=true
	var layer:=CanvasLayer.new();layer.layer=40;root.add_child(layer)
	label=Label.new();label.position=Vector2(48,42);label.add_theme_font_override("font",load("res://assets/ui/NotoSansSC.otf"));label.add_theme_font_size_override("font_size",22);layer.add_child(label)
	var skeleton: Skeleton3D=mission.player.get_node("Model").skeleton
	await frames(12)
	await shot("01_full_set_front","九部位护甲 · 正面",Vector3(2.4,1.4,9.4),Vector3(0,1.0,12))
	await shot("02_full_set_back","九部位护甲 · 背面",Vector3(-2.4,1.4,14.6),Vector3(0,1.0,12))
	await shot("03_helmet","头盔 · 开放式面部与耳侧护片",Vector3(0.43,1.75,11.12),Vector3(0,1.68,12),36)
	await shot("04_shoulders_chest","独立左右肩甲 · 胸背甲",Vector3(0.85,1.5,10.7),Vector3(0,1.35,12),38)
	for side in ["l","r"]:
		var idx:=skeleton.find_bone("hand_"+side)
		var hand:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(idx).origin
		await shot("05_glove_"+side,"左护手 · 手指分节" if side=="l" else "右护手 · 手腕分节",hand+Vector3(-0.38 if side=="l" else 0.38,0.16,-0.6),hand+Vector3.UP*0.04,38)
	await shot("06_belt","装甲腰带 · 骨盆挂接",Vector3(0.6,1.12,11.0),Vector3(0,1.04,12),38)
	await shot("07_legs","双腿护甲 · 膝关节留空",Vector3(0.85,0.72,10.5),Vector3(0,0.62,12),38)
	await shot("08_boots","装甲战靴 · 踝与脚趾分节",Vector3(0.55,0.32,11.0),Vector3(0,0.14,12),38)
	Input.action_press("crouch");await frames(30)
	await shot("09_crouch_fit","全套蹲伏 · 关节适配",Vector3(1.8,1.1,10.0),Vector3(0,0.75,12),40)
	Input.action_release("crouch");await frames(20)
	print("FULL_ARMOR_VISUAL_INSPECTION|complete")
	quit()
