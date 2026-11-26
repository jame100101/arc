extends RefCounted
## QA-only evidence recorder. It never issues input or changes game state.
var table: Array[Dictionary] = []
var tree: SceneTree
var weapon: Node3D
var hud: Node
var mission: Node3D
var first: int
var root_path: String
var faults := 0

func begin(t: SceneTree, gun: Node3D, overlay: Node, field: Node3D, output: String) -> void:
	tree = t
	weapon = gun
	hud = overlay
	mission = field
	first = Engine.get_process_frames()
	root_path = output.get_base_dir()
	tree.process_frame.connect(_record)

func _record() -> void:
	var tick := Engine.get_process_frames()
	if (tick-first)%4 != 0: return
	var actors := {}
	for property in ["side_jammer","side_inspector","side_reinforcement"]:
		var target: Node3D = mission.get(property)
		if is_instance_valid(target): actors[property] = [int(target.get("accepted_hits")) if property!="side_reinforcement" else -1,float(target.get("_health"))]
	var values: Dictionary = hud.get("_instruments").combat_values(mission.get_ui_state())
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		var png := tree.root.get_texture().get_image()
		if png == null or png.get_size()!=Vector2i(1280,800) or png.save_png(root_path.path_join("%04d.png"%table.size()))!=OK:
			faults+=1
	table.append({"step":tick,"shots":weapon.shots_fired,"id":weapon.equipped_item_id(),"actors":actors,
		"ammo":values.get("ammo"),"reserve":values.get("reserve"),"ratio":values.get("charge_ratio"),"charging":values.get("charging")})

func stop() -> bool:
	tree.process_frame.disconnect(_record)
	var file := FileAccess.open(root_path.path_join("samples.json"),FileAccess.WRITE)
	if file == null:return false
	file.store_string(JSON.stringify({"driver":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"faults":faults,"samples":table},"  "))
	file.close()
	return faults==0 and table.size()>2
