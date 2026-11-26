extends RefCounted
## Read-only instruments. Geometry, facing and velocity come from the live scene.
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
const MAP_PANEL := Rect2(1048,30,192,224)
const MAP_AREA := Rect2(1054,76,130,130)
const COMBAT_SCALE := 0.55
const COMBAT_ANCHOR := Vector2(1240,682)
const STATUS_PANEL := Rect2(1053,611.6,187,71.0)
const MAP_RANGE_METERS := 26.0
var _weapon_hud = preload("res://scripts/ui/weapon_hud_catalog.gd").new()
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
	_clear_live_scene_map()
	mission = world as Node3D
	player = actor as CharacterBody3D
	world_bounds = Rect2()
	ground_height = 0.0
	obstacles.clear()
	map_ready = false
	if mission == null or player == null: return
	var floors: Array = mission.minimap_floor_bodies() if mission.has_method("minimap_floor_bodies") else [mission.find_child("Foundation",true,false)]
	for floor in floors:
		if not floor is Node3D: continue
		var bounds := _footprint(floor)
		if not bounds.has_area(): continue
		var floor_mesh := floor.get_child(0) as MeshInstance3D
		var half: Vector3 = (floor_mesh.mesh as BoxMesh).size * 0.5
		var basis := floor_mesh.global_basis
		var top := floor_mesh.global_position.y + absf(basis.x.y)*half.x + absf(basis.y.y)*half.y + absf(basis.z.y)*half.z
		ground_height = maxf(ground_height,top) if world_bounds.has_area() else top
		world_bounds = world_bounds.merge(bounds) if world_bounds.has_area() else bounds
	for body in mission.find_children("*","StaticBody3D",true,false):
		if not body in floors and body.get_child_count() > 0 and body.get_child(0) is MeshInstance3D:
			obstacles.append(body)
	map_ready = world_bounds.has_area()
	if map_ready: create_live_scene_map()

func _clear_live_scene_map() -> void:
	set_map_visible(false)
	for node in [_map_image, _map_viewport]:
		if is_instance_valid(node):
			if node.get_parent() != null: node.get_parent().remove_child(node)
			node.queue_free()
	_map_image = null
	_map_viewport = null
	_map_camera = null

func _footprint(body: Node3D) -> Rect2:
	if body.get_child_count() == 0: return Rect2()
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
	if not is_instance_valid(mission) or not is_instance_valid(player) or not map_ready: return result
	var provider := &"minimap_markers"
	if state.get("survey_run", false) and mission.has_method(&"survey_minimap_markers"):
		provider = &"survey_minimap_markers"
	elif state.get("relay_run", false) and mission.has_method(&"relay_minimap_markers"):
		provider = &"relay_minimap_markers"
	if mission.has_method(provider):
		for marker: Dictionary in mission.call(provider):
			var world: Vector3 = marker.world
			if world.is_finite() and marker_inside_circle(world):
				result.append({"id": marker.id, "kind": marker.kind, "world": world,
					"position": world_to_map(world), "active": bool(marker.get("active", false))})
		return result
	var targets: Variant = mission.get("_targets")
	if not targets is Array: return result
	for target in targets:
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

## Native 10px map glyphs; reference images are not runtime dependencies.
func _draw_map_marker(s: Control, center: Vector2, kind: String) -> void:
	var bg := Color("292c31")
	var paper := Color("f2f4f0")
	match kind:
		"supply":
			s.draw_rect(Rect2(center-Vector2(4,3),Vector2(8,6)),Color("e6605b"))
			s.draw_rect(Rect2(center-Vector2(1,3),Vector2(2,6)),bg)
		"exit":
			s.draw_rect(Rect2(center+Vector2(-4,-4),Vector2(4,8)),paper,false,1.0)
			s.draw_line(center+Vector2(-2,0),center+Vector2(4,0),paper,1.0,true)
			s.draw_polyline(PackedVector2Array([center+Vector2(2,-2),center+Vector2(4,0),center+Vector2(2,2)]),paper,1.0,true)
		_:
			s.draw_rect(Rect2(center-Vector2(4,3),Vector2(8,6)),paper)
			s.draw_line(center+Vector2(-2,-1),center+Vector2(2,-1),bg,1.0)
			s.draw_line(center+Vector2(0,3),center+Vector2(0,4),paper,1.0)

func draw_map(state: Dictionary) -> void:
	# Circular frame follows the reference; terrain is rendered from this actual world.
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
		_draw_map_marker(s, marker.position, marker.kind)
		if bool(marker.get("active", marker.world.distance_to(Vector3(state.get("target_world",Vector3.ZERO))) < 0.2)):
			s.draw_arc(marker.position,6,0,TAU,24,Color("f3a924"),0.8,true)
	var direction := facing_direction()
	var right := Vector2(-direction.y,direction.x)
	var cone := PackedVector2Array([center,center+direction*39+right*18,center+direction*39-right*18])
	s.draw_colored_polygon(cone,Color(0.72,0.72,0.72,0.48))
	s.draw_circle(center,3.6,Color("9beb40"))
	s.draw_colored_polygon(PackedVector2Array([center+direction*8,center+direction*4+right*2,center+direction*4-right*2]),Color("9beb40"))
	# Direction is visible, explanation/debug legend is not part of the game HUD.
	hud._scene_text(Vector2(center.x-4,MAP_AREA.position.y-10),"N",10,UI.PAPER,true)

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

func combat_values(state: Dictionary) -> Dictionary:
	# Read only the live authorities. No screenshot numbers or synthetic inventory.
	var bars := bar_values(state)
	var firearm: Node = mission.get("firearm") as Node if is_instance_valid(mission) else null
	var live: Dictionary = firearm.hud_snapshot() if is_instance_valid(firearm) else {}
	var firearm_id := str(live.get("item_id",""))
	var display: Dictionary = _weapon_hud.resolve_equipped(state.get("melee",{}),firearm_id)
	return {"display":display,"health_ratio":bars.health_ratio,"energy_ratio":bars.energy_ratio,
		"connected":bars.connected,"alive":bars.alive,
		"rifle":is_instance_valid(firearm),"equipped":not firearm_id.is_empty(),
		"ammo":int(live.get("ammo",0)),"reserve":int(live.get("reserve",0)),
		"capacity":int(live.get("capacity",0)),"reloading":bool(live.get("reloading",false)),
		"reload_ratio":float(live.get("reload_ratio",0.0)),
		"charging":bool(live.get("charging",false)),"charge_ratio":float(live.get("charge_ratio",0.0))}

func draw_status(state: Dictionary,_data: Dictionary) -> void:
	var live := combat_values(state)
	var s: Control = hud._surface
	# Compact corner group: 55% of the first revision, anchored at the same margin.
	# Text is still rasterized at final pixel size rather than downscaled as an image.
	var saved_origin: Vector2 = hud._draw_origin
	var saved_scale: float = hud._draw_scale
	hud._draw_origin = saved_origin+COMBAT_ANCHOR*(1.0-COMBAT_SCALE)*saved_scale
	hud._draw_scale = saved_scale*COMBAT_SCALE
	s.draw_set_transform(hud._draw_origin,0,Vector2.ONE*hud._draw_scale)
	var white := Color("e7e7e5")
	var muted := Color("929594")
	var line := Color(0.63,0.65,0.64,0.42)
	var fill := Color(0.035,0.043,0.047,0.79)
	var active := bool(live.display.show_ammo)
	var display: Dictionary = live.display
	# Four health segments, in the same compact strip as the supplied reference.
	for index in 4:
		var slot := Rect2(960+index*69,574,66,11)
		s.draw_rect(slot,Color(0.025,0.03,0.03,0.76))
		var fraction := clampf(float(live.health_ratio)*4.0-index,0,1)
		if fraction>0: s.draw_rect(Rect2(slot.position,Vector2(slot.size.x*fraction,slot.size.y)),Color("b9bcba"))
	# The cross is a health indicator, not a fake medkit button or consumable count.
	s.draw_rect(Rect2(900,592,46,42),fill)
	s.draw_rect(Rect2(900,592,46,42),line,false,1.0)
	s.draw_rect(Rect2(919,602,8,22),white)
	s.draw_rect(Rect2(912,609,22,8),white)
	# Real stamina is the small ring below the health icon.
	s.draw_arc(Vector2(923,656),11,-PI*0.5,PI*1.5,40,Color(0.04,0.05,0.05,0.8),3,true)
	if float(live.energy_ratio)>0:
		s.draw_arc(Vector2(923,656),11,-PI*0.5,-PI*0.5+TAU*float(live.energy_ratio),40,muted,2,true)
	if not live.connected: hud._text(Vector2(919,660),"–",12,muted,true)
	# The card always reflects the actually held weapon, not the issued rifle.
	s.draw_rect(Rect2(960,592,276,80),fill)
	s.draw_rect(Rect2(960,592,276,80),line,false,1.0)
	s.draw_line(Vector2(1195,592),Vector2(1195,672),line,1.0)
	if active:
		hud._scene_text(Vector2(975,628),str(live.ammo).pad_zeros(2),32,white,true)
		hud._text(Vector2(978,653),str(live.reserve),18,muted,true)
		_weapon_hud.draw_icon(s,str(display.icon),Rect2(1040,607,136,40),white)
		for index in 3:
			s.draw_line(Vector2(1156+index*7,652),Vector2(1160+index*7,643),white,2,true)
	else:
		_weapon_hud.draw_icon(s,str(display.icon),Rect2(976,600,204,42),white)
		hud._scene_text(Vector2(977,660),str(display.label),18,muted)
	if not str(display.offhand).is_empty():
		var secondary: Dictionary = _weapon_hud.describe(str(display.offhand))
		_weapon_hud.draw_icon(s,str(secondary.icon),Rect2(1202,608,27,34),white)
		hud._text(Vector2(1210,660),str(secondary.slot),16,muted,true)
	elif not str(display.slot).is_empty():
		hud._text(Vector2(1210,638),str(display.slot),18,muted,true)
	# Only a contextual action label. No stance, speed, state, force, or key wall.
	if live.reloading:
		hud._scene_text(Vector2(1068,565),"装填中",16,white)
	elif live.charging:
		hud._scene_text(Vector2(1068,565),"蓄力中",16,white)
	elif active and int(live.ammo)==0:
		hud._scene_text(Vector2(1097,565),"R  换弹" if int(live.reserve)>0 else "弹药耗尽",16,white)
	var progress: float = live.reload_ratio if live.reloading else (live.charge_ratio if live.charging else float(live.ammo)/maxf(1,float(live.capacity)) if active else 0.0)
	if active:
		s.draw_rect(Rect2(960,679,235,3),Color(0.035,0.043,0.047,0.7))
		if progress>0:s.draw_rect(Rect2(960,679,235*progress,3),white)
	hud._draw_origin = saved_origin
	hud._draw_scale = saved_scale
	s.draw_set_transform(saved_origin,0,Vector2.ONE*saved_scale)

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
	if not is_instance_valid(_map_image) or not is_instance_valid(_map_viewport): return
	var show_scene := visible and is_instance_valid(mission) and is_instance_valid(player)
	_map_image.visible = show_scene
	_map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_scene else SubViewport.UPDATE_DISABLED

func update_live_scene_map() -> void:
	if not is_instance_valid(_map_camera) or not is_instance_valid(_map_image) or not is_instance_valid(player): return
	var pos := player.global_position
	_map_camera.global_position = Vector3(pos.x,60,pos.z)
	_map_camera.look_at(Vector3(pos.x,0,pos.z),Vector3.FORWARD)
	_map_image.position = hud._draw_origin+MAP_AREA.position*hud._draw_scale
	_map_image.size = MAP_AREA.size*hud._draw_scale
