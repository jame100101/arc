extends RefCounted
## Read-only instruments. Geometry, facing and velocity come from the live scene.
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
const MAP_PANEL := Rect2(1048,30,192,224)
const MAP_AREA := Rect2(1054,76,130,130)
const STATUS_PANEL := Rect2(40,30,244,140)
const MAP_RANGE_METERS := 26.0
const PLAYER_PORTRAIT := preload("res://assets/ui/wenrexa/field-reference/player-portrait-reference.png")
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
var _map_viewport: SubViewport
var _map_camera: Camera3D
var _map_image: TextureRect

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
	if map_ready: create_live_scene_map()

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
	# Circular frame follows the reference; terrain is rendered from this actual world.
	hud._scene_text(Vector2(1048,44),"MAP",12,UI.PAPER,true)
	if not map_ready:
		hud._scene_text(Vector2(1054,100),"地图未接入",12,UI.MUTED)
		return
	var s: Control = hud._surface
	var center := MAP_AREA.get_center()
	var radius := MAP_AREA.size.x*0.5
	update_live_scene_map()
	s.draw_arc(center,radius+1,0,TAU,96,Color("050305"),1.8,true)
	# Geometry is live through the shared World3D SubViewport; these task symbols are live too.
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
	hud._scene_text(Vector2(1054,225),"实时场景 · 实时任务标记",9,UI.MUTED)
	hud._scene_text(Vector2(1054,242),"M 收起" if not hud._using_pad else "→ 收起",9,UI.MUTED)
	hud._scene_text(Vector2(1144,242),"北向固定",9,UI.MUTED)

func bar_values(state: Dictionary) -> Dictionary:
	var data: Dictionary = state.get("player_stats",{})
	if data.is_empty():
		return {"connected":false,"health_ratio":0.0,"energy_ratio":0.0,"health_text":"- / -","energy_text":"- / -","level_text":"-","alive":true}
	var health_max := maxf(1,float(data.get("max_health",1)))
	var energy_max := maxf(1,float(data.get("max_energy",1)))
	return {"connected":true,"health_ratio":clampf(float(data.get("health",0))/health_max,0,1),"energy_ratio":clampf(float(data.get("energy",0))/energy_max,0,1),"health_text":"%d/%d" % [int(data.get("health",0)),int(health_max)],"energy_text":"%d/%d" % [ceili(float(data.get("energy",0))),int(energy_max)],"level_text":str(data.get("level",1)),"alive":bool(data.get("alive",true))}

func _reference_bar(points: PackedVector2Array,ratio: float,color: Color,blue := false) -> void:
	var s: Control = hud._surface
	s.draw_colored_polygon(points,Color("646464"))
	var left := points[0].x
	var top := points[0].y
	var right := left
	var bottom := top
	for p in points:
		right = maxf(right,p.x)
		bottom = maxf(bottom,p.y)
	if ratio >= 1.0:
		s.draw_colored_polygon(points,color)
	elif ratio > 0:
		var end := left+(right-left)*ratio
		var bevel := minf(10,(end-left)*0.45)
		var fill := PackedVector2Array([Vector2(left,top),Vector2(end,top),Vector2(end-bevel,bottom),Vector2(left,bottom)]) if blue else PackedVector2Array([Vector2(left,top),Vector2(end-bevel,top),Vector2(end,bottom),Vector2(left,bottom)])
		for clipped in Geometry2D.intersect_polygons(points,fill):
			s.draw_colored_polygon(clipped,color)
	var rim := points.duplicate()
	rim.append(points[0])
	s.draw_polyline(rim,Color("050305"),1.6,true)

func draw_status(state: Dictionary,data: Dictionary) -> void:
	var bars := bar_values(state)
	hud._scene_text(Vector2(40,43),"PLAYER STATS",12,UI.PAPER,true)
	_reference_bar(PackedVector2Array([Vector2(110,67),Vector2(251,67),Vector2(256,68),Vector2(261,72),Vector2(267,86),Vector2(110,86)]),bars.health_ratio,Color("cc0100"))
	_reference_bar(PackedVector2Array([Vector2(110,89),Vector2(252,89),Vector2(251,95),Vector2(248,102),Vector2(243,107),Vector2(110,107)]),bars.energy_ratio,Color("0093ce"),true)
	hud._text(Vector2(164,80),bars.health_text,9,UI.PAPER,true)
	hud._text(Vector2(158,102),bars.energy_text,9,UI.PAPER,true)
	hud._surface.draw_texture_rect(PLAYER_PORTRAIT,Rect2(40,50,78.67,82.67),false)
	hud._surface.draw_circle(Vector2(52,120),11.5,Color("050305"))
	hud._text(Vector2(49,124),bars.level_text,10,UI.PAPER,true)
	hud._scene_text(Vector2(40,145),"红：生命 · 蓝：体力 / 实时" if bars.connected else "人物数据未接入",10,UI.MUTED)
	var battery := "已接入" if bool(state.get("powered",false)) else ("1/1" if bool(state.get("battery",false)) else "0/1")
	var motion := motion_caption(data) if bars.alive else "无法行动"
	var live := "%s %.1f m/s · 物资 %d/2 · 电池 %s" % [motion,float(data.get("speed",0)),int(state.get("supplies",0)),battery]
	hud._scene_text(Vector2(40,164),live,10,UI.PAPER)
	var armor: Dictionary = state.get("armor",{})
	var caption := "护甲  未装备 · 靠近地面护甲按住 E"
	if int(armor.get("equipped_count",0))>0:
		caption = "护甲 %d/9 · 耐久 %d/%d · 跌落吸收 %.0f%%" % [armor.equipped_count,armor.total_durability,armor.total_max_durability,float(armor.total_absorption)*100.0]
	hud._scene_text(Vector2(40,181),caption,10,Color("9fc2b9"))

func create_live_scene_map() -> void:
	_map_viewport = SubViewport.new()
	_map_viewport.name = "LiveSceneMinimap"
	_map_viewport.size = Vector2i(384,384)
	_map_viewport.world_3d = mission.get_world_3d()
	_map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_map_viewport.audio_listener_enable_2d = false
	_map_viewport.audio_listener_enable_3d = false
	hud.add_child(_map_viewport)
	_map_camera = Camera3D.new()
	_map_camera.name = "SceneMapCamera"
	_map_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_map_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_map_camera.size = MAP_RANGE_METERS*2.0
	_map_camera.near = 0.1
	_map_camera.far = 120.0
	_map_viewport.add_child(_map_camera)
	_map_camera.current = true
	_map_image = TextureRect.new()
	_map_image.name = "CircularSceneMap"
	_map_image.texture = _map_viewport.get_texture()
	_map_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_image.stretch_mode = TextureRect.STRETCH_SCALE
	_map_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_image.show_behind_parent = true
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; void fragment(){if(length(UV-vec2(0.5))>0.5){discard;}COLOR=texture(TEXTURE,UV);}"
	var material := ShaderMaterial.new()
	material.shader = shader
	_map_image.material = material
	hud._surface.add_child(_map_image)
	update_live_scene_map()

func set_map_visible(visible: bool) -> void:
	if not is_instance_valid(_map_image): return
	_map_image.visible = visible
	_map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED

func update_live_scene_map() -> void:
	if not is_instance_valid(_map_camera) or player == null: return
	var pos := player.global_position
	_map_camera.global_position = Vector3(pos.x,60,pos.z)
	_map_camera.look_at(Vector3(pos.x,0,pos.z),Vector3.FORWARD)
	_map_image.position = hud._draw_origin+MAP_AREA.position*hud._draw_scale
	_map_image.size = MAP_AREA.size*hud._draw_scale
