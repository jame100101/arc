extends RefCounted
## Read-only instruments. Geometry, facing and velocity come from the live scene.
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
const MAP_PANEL := Rect2(1048,30,192,224)
const MAP_AREA := Rect2(1054,76,130,130)
const STATUS_PANEL := Rect2(40,30,244,140)
const MAP_RANGE_METERS := 26.0
const PLAYER_EXAMPLE := preload("res://assets/ui/wenrexa/field-reference/player-stats-example.png")
const TERRAIN_EXAMPLE := preload("res://assets/ui/wenrexa/field-reference/map-terrain-example.png")
const SUPPLY_ICON := preload("res://assets/ui/wenrexa/field-reference/supply-red.png")
const CONSOLE_ICON := preload("res://assets/ui/wenrexa/field-reference/console-white.png")
const EXIT_ICON := preload("res://assets/ui/wenrexa/field-reference/exit-white.png")
var hud: CanvasLayer
var mission: Node3D
var player: CharacterBody3D
var world_bounds := Rect2()
var obstacles: Array[StaticBody3D] = []
var map_ready := false
var ground_height := 0.0

func _init(host: CanvasLayer) -> void:
	hud = host

func bind_world(world: Node, actor: Node) -> void:
	mission = world as Node3D
	player = actor as CharacterBody3D
	if mission == null or player == null: return
	var floor := mission.find_child("Foundation",true,false)
	if floor == null: return
	world_bounds = _footprint(floor)
	var floor_mesh: MeshInstance3D = floor.get_child(0)
	ground_height = floor_mesh.global_position.y+floor_mesh.mesh.size.y*0.5
	for body in mission.find_children("*","StaticBody3D",true,false):
		if body != floor and body.get_child_count() > 0 and body.get_child(0) is MeshInstance3D:
			obstacles.append(body)
	map_ready = world_bounds.size.x > 0 and world_bounds.size.y > 0

func _footprint(body: Node3D) -> Rect2:
	var mesh := body.get_child(0) as MeshInstance3D
	if mesh == null or not mesh.mesh is BoxMesh: return Rect2()
	var half: Vector3 = mesh.mesh.size * 0.5
	var result := Rect2()
	var first := true
	for x in [-1,1]:
		for y in [-1,1]:
			for z in [-1,1]:
				var world: Vector3 = mesh.global_transform * (half * Vector3(x,y,z))
				var p := Vector2(world.x,world.z)
				if first:
					result = Rect2(p,Vector2.ZERO)
					first = false
				else: result = result.expand(p)
	return result


func obstacle_visible_on_map(body: StaticBody3D) -> bool:
	if not is_instance_valid(body) or body.collision_layer == 0: return false
	var mesh := body.get_child(0) as MeshInstance3D
	if mesh == null or not mesh.mesh is BoxMesh: return false
	var half: Vector3 = mesh.mesh.size*0.5
	var basis := mesh.global_basis
	var bottom := mesh.global_position.y-absf(basis.x.y)*half.x-absf(basis.y.y)*half.y-absf(basis.z.y)*half.z
	# The overhead gate header and a raised gate must not paint a false wall.
	return bottom < ground_height+player.stand_height

func map_rect() -> Rect2:
	return MAP_AREA if map_ready else Rect2()

func world_to_map(world: Vector3) -> Vector2:
	if not map_ready: return Vector2.ZERO
	var delta := Vector2(world.x-player.global_position.x,world.z-player.global_position.z)
	return MAP_AREA.get_center()+delta*(MAP_AREA.size.x*0.5/MAP_RANGE_METERS)

func marker_inside_circle(world: Vector3) -> bool:
	return world_to_map(world).distance_to(MAP_AREA.get_center()) <= MAP_AREA.size.x*0.5-6

func live_markers(state: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if mission == null or not map_ready: return result
	for target in mission._targets:
		if bool(target.taken) or (target.kind == "console" and bool(state.get("powered",false))): continue
		if marker_inside_circle(target.point):
			result.append({"id":str(target.id),"kind":str(target.kind),"world":target.point,"position":world_to_map(target.point)})
	var exit: Vector3 = mission.EXIT_CENTER
	if marker_inside_circle(exit): result.append({"id":"extraction","kind":"exit","world":exit,"position":world_to_map(exit)})
	return result

func facing_direction() -> Vector2:
	if player == null: return Vector2.UP
	var forward: Vector3 = player.get_facing_forward()
	return Vector2(forward.x,forward.z).normalized()

func motion_caption(data: Dictionary) -> String:
	var state := str(data.get("state",""))
	var names := {"AIR":"空中","SLIDE":"滑铲","ROLL":"翻滚","VAULT":"翻越","MANTLE":"攀爬"}
	if names.has(state): return names[state]
	if bool(data.get("crouched",false)): return "蹲行" if float(data.get("speed",0)) > 0.2 else "蹲伏"
	if bool(data.get("aim",false)): return "聚焦"
	if float(data.get("speed",0)) > 0.2:
		return "疾跑" if bool(data.get("sprint",false)) else ("步行" if bool(data.get("walk",false)) else "移动")
	return "站立"

func draw_map(state: Dictionary) -> void:
	# Reuse the supplied circular terrain component, not the v3 rectangular map.
	hud._scene_text(Vector2(1048,44),"MAP",12,UI.PAPER,true)
	if not map_ready:
		hud._scene_text(Vector2(1054,100),"地图未接入",12,UI.MUTED)
		return
	var s: Control = hud._surface
	var center := MAP_AREA.get_center()
	var radius := MAP_AREA.size.x*0.5
	s.draw_circle(center,radius+1,Color("050305"))
	s.draw_texture_rect(TERRAIN_EXAMPLE,MAP_AREA,false)
	# The supplied terrain art is explicitly an example. All these symbols are live.
	for marker in live_markers(state):
		var icon: Texture2D = SUPPLY_ICON if marker.kind == "supply" else (EXIT_ICON if marker.kind == "exit" else CONSOLE_ICON)
		s.draw_texture_rect(icon,Rect2(marker.position-Vector2(5,5),Vector2(10,10)),false)
		if marker.world.distance_to(Vector3(state.get("target_world",Vector3.ZERO))) < 0.2:
			s.draw_arc(marker.position,6,0,TAU,24,Color("f3a924"),0.8,true)
	var direction := facing_direction()
	var right := Vector2(-direction.y,direction.x)
	var cone := PackedVector2Array([center,center+direction*39+right*18,center+direction*39-right*18])
	s.draw_colored_polygon(cone,Color(0.72,0.72,0.72,0.48))
	s.draw_circle(center,3.6,Color("9beb40"))
	s.draw_colored_polygon(PackedVector2Array([center+direction*8,center+direction*4+right*2,center+direction*4-right*2]),Color("9beb40"))
	# Same four small colored legend silhouettes as the supplied preview.
	var colors := [Color("f4f4f4"),Color("e71309"),Color("9beb40"),Color("f3a924")]
	for i in colors.size():
		var p := Vector2(1198+i*10,141)
		s.draw_circle(p,2.6,colors[i])
		s.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-7),p+Vector2(-2,-4),p+Vector2(2,-4)]),colors[i])
	hud._scene_text(Vector2(1054,225),"示例底图 · 实时任务标记",9,UI.MUTED)
	hud._scene_text(Vector2(1054,242),"M 收起" if not hud._using_pad else "→ 收起",9,UI.MUTED)
	hud._scene_text(Vector2(1144,242),"北向固定",9,UI.MUTED)

func draw_status(state: Dictionary, data: Dictionary) -> void:
	# Actual pixels from the user's chosen preview preserve portrait/bar/badge geometry.
	# There is no gameplay HP/MP/level source: those exact reference values are examples.
	hud._scene_text(Vector2(40,43),"PLAYER STATS",12,UI.PAPER,true)
	hud._surface.draw_texture_rect(PLAYER_EXAMPLE,Rect2(40,50,230,82.67),false)
	hud._scene_text(Vector2(40,145),"头像 / 生命 / 魔力 / 等级：示例",10,UI.MUTED)
	var battery := "已接入" if bool(state.get("powered",false)) else ("1/1" if bool(state.get("battery",false)) else "0/1")
	var live := "%s %.1f m/s · 物资 %d/2 · 电池 %s" % [motion_caption(data),float(data.get("speed",0)),int(state.get("supplies",0)),battery]
	hud._scene_text(Vector2(40,164),live,10,UI.PAPER)
