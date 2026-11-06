extends Node3D
## Melee authority: inventory, finite attacks, stamina, guard cones, swept hits.
signal feedback(message: String)
signal combat_event(event: Dictionary)
const Catalog = preload("res://scripts/game/melee_catalog.gd")
const WeaponVisual = preload("res://scripts/game/melee_visual.gd")
const Trail = preload("res://scripts/game/melee_trail.gd")
const Target = preload("res://scripts/game/melee_target.gd")
const SPAWNS := {"sword":Vector3(-2.0,0,15.2),"axe":Vector3(-5.1,0,15.2),"spear":Vector3(-8.2,0,15.2),"shield":Vector3(-11.3,0,15.2)}
var mission: Node3D
var player: PlayerController
var vitals: FieldVitals
var pose: SkeletonModifier3D
var targets: Array[Dictionary] = []
var items: Array[Dictionary] = []
var main_hand := ""
var off_hand := ""
var two_handed := false
var phase := "idle"
var progress := 0.0
var phase_time := 0.0
var attack_id := 0
var hit_count := 0
var blocked_count := 0
var guard_break_count := 0
var last_damage := 0
var last_absorbed := 0
var last_event := ""
var _attack_spec: Dictionary = {}
var _already_hit: Array[int] = []
var _last_tip := Vector3.ZERO
var _last_base := Vector3.ZERO
var _sweep_valid := false
var _guard_time := 0.0
var _release_latch := false
var _attack_held := false
var trail: MeshInstance3D
var training_targets: Array[StaticBody3D] = []
var obstructed := false

func _ready() -> void:
	mission=get_parent();player=mission.player;vitals=mission.get_node("FieldVitals")
	player.collision_mask |= 8
	pose=player.get_node("Model").melee_pose
	for action in [["weapon_sword",KEY_1],["weapon_axe",KEY_2],["weapon_spear",KEY_3],["weapon_shield",KEY_4],["weapon_grip",KEY_X],["weapon_stow",KEY_F],["training_toggle",KEY_T]]:
		mission._ensure_action(action[0],action[1])
	if not InputMap.has_action("melee_attack"):
		InputMap.add_action("melee_attack")
		var mouse:=InputEventMouseButton.new();mouse.button_index=MOUSE_BUTTON_LEFT;InputMap.action_add_event("melee_attack",mouse)
		var pad:=InputEventJoypadMotion.new();pad.axis=JOY_AXIS_TRIGGER_RIGHT;pad.axis_value=1;InputMap.action_add_event("melee_attack",pad)
	# Local worklights make material/hand contacts legible in the shadowed bay.
	for x in [-7.0,5.0]:
		var light:=OmniLight3D.new();light.name="ArmoryWorklight";light.position=Vector3(x,3.8,12.0)
		light.light_color=Color(0.77,0.89,1.0);light.light_energy=1.5;light.omni_range=12.0
		add_child(light)
	for kind in Catalog.KINDS: _create_pickup(kind,SPAWNS[kind])
	trail=Trail.new();trail.name="WeaponTipTrail";add_child(trail)
	for index in 2:
		var target:=Target.new();target.name="GuardRig" if index else "StrikeTarget";target.combat=self;target.striker=index==1
		target.position=Vector3(3.2 if index==0 else 7.5,0,15.0)
		add_child(target);training_targets.append(target)
	var controls:=mission.get_node("FieldControls")
	controls.menu_changed.connect(_on_menu_changed)
	_update_pose()

func _create_pickup(kind:String,pos:Vector3) -> void:
	var body:=Node3D.new();body.name="weapon_"+kind;add_child(body);body.position=pos
	var visual:Node3D=WeaponVisual.build_pickup(kind);body.add_child(visual)
	var tag:=Label3D.new();tag.text=Catalog.DATA[kind].name+"\nE · "+str(Catalog.DATA[kind].span.x)+"×"+str(Catalog.DATA[kind].span.y)
	tag.font=load("res://assets/ui/NotoSansSC.otf") if ResourceLoader.exists("res://assets/ui/NotoSansSC.otf") else null
	tag.position=Vector3(0,1.0,0);tag.font_size=34;tag.pixel_size=0.005;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;body.add_child(tag)
	targets.append({"id":"weapon_"+kind,"kind":"weapon","weapon":kind,"label":"拾取 · "+str(Catalog.DATA[kind].name),"point":pos+Vector3.UP*0.35,"body":body,"visual":body,"taken":false})

func _unhandled_input(event:InputEvent) -> void:
	if event.is_echo() or not _can_act():return
	for kind in Catalog.KINDS:
		if event.is_action_pressed("weapon_"+kind):equip_weapon(kind);return
	if event.is_action_pressed("weapon_grip"):toggle_grip()
	elif event.is_action_pressed("weapon_stow"):
		stow_weapon("main");stow_weapon("off")
	elif event.is_action_pressed("training_toggle"):
		var rig:Node3D=training_targets[1];rig.armed=not rig.armed;rig.clock=0.0;rig._update_label()
		feedback.emit("格挡训练器 "+("已启用 · 每 2.1 秒攻击" if rig.armed else "已关闭"))

func _on_menu_changed(_open:bool) -> void:
	cancel_combat()
	_release_latch=true
	_attack_held=Input.is_action_pressed("melee_attack")

func _can_act() -> bool:
	return player.input_enabled and vitals.health>0 and not mission.completed and player.state==PlayerController.State.GROUND and player.is_on_floor() and not player.is_pushing and not Input.is_action_pressed("interact")

func _physics_process(delta:float) -> void:
	var attack_down:=Input.is_action_pressed("melee_attack")
	var attack_edge:=attack_down and not _attack_held
	_attack_held=attack_down
	if _release_latch:
		if not attack_down and not Input.is_action_pressed("aim"):_release_latch=false
		else:attack_edge=false
	if not _can_act():
		cancel_combat();_update_pose();return
	_update_clearance()
	if phase=="idle" and attack_edge and not _release_latch:request_attack()
	var wants_guard:=Input.is_action_pressed("aim") and not _release_latch and (main_hand!="" or off_hand!="")
	if phase in ["idle","block"]:
		if wants_guard and vitals.energy>0:
			if phase!="block":phase="block";phase_time=0.0;_guard_time=0.0
			_guard_time+=delta
			vitals._spend(delta*(5.0 if off_hand=="shield" else 8.0))
		else:
			phase="idle";phase_time=0.0
	else:
		phase_time+=delta
		var duration:=_phase_duration()
		progress=clampf(phase_time/duration,0,1)
		if phase_time>=duration:
			phase_time=0;progress=0
			match phase:
				"windup":phase="attack";_sweep_valid=false
				"attack":phase="recovery";_sweep_valid=false
				_:phase="idle"
	_update_pose()
	player.melee_busy=phase in ["windup","attack","recovery","block","stagger"]
	player.melee_speed_limit=1.25 if phase=="block" else (1.7 if player.melee_busy else 99.0)
	if phase=="attack" and is_instance_valid(pose):
		# Pose modifier updates once per rendered animation frame. Sweeps include
		# previous pose and interpolate intermediate blade segments, never deal DPS.
		_sweep(pose.get_weapon_base_world(),pose.get_weapon_tip_world())
	else:_sweep_valid=false

func _phase_duration() -> float:
	if phase=="stagger":return 0.75
	return maxf(0.01,float(_attack_spec.get(phase,0.1)))

func _update_pose() -> void:
	if not is_instance_valid(pose):return
	var enabled:=vitals.health>0 and player.state==PlayerController.State.GROUND and not player.is_pushing
	pose.set_combat_state(main_hand,two_handed,off_hand=="shield",phase,progress,enabled)

func _update_clearance() -> void:
	if main_hand=="" or not is_instance_valid(pose):obstructed=false;return
	if phase not in ["idle","block"]:return
	var segment:PackedVector3Array=pose.get_clearance_segment_world()
	if segment.size()<2 or segment[0]==Vector3.ZERO:return
	obstructed=not can_world_hit(player.global_position+Vector3.UP*1.3,segment[0]) or not can_world_hit(segment[0],segment[1])
	pose.blocked_pose=obstructed

func request_attack() -> bool:
	if not _can_act() or main_hand=="" or phase!="idle" or _release_latch:return false
	if obstructed:feedback.emit("武器前方受阻 · 后退再攻击");return false
	var data:Dictionary=Catalog.DATA[main_hand]
	var cost:=float(data.two_cost if two_handed else data.cost)
	if vitals.energy<cost:feedback.emit("体力不足 · 无法攻击");return false
	vitals._spend(cost)
	_attack_spec={"windup":data.two_windup if two_handed else data.windup,"attack":data.two_active if two_handed else data.active,"recovery":data.two_recovery if two_handed else data.recovery,"damage":data.two_damage if two_handed else data.damage}
	attack_id+=1;_already_hit.clear();phase="windup";phase_time=0;progress=0;_sweep_valid=false
	mission.cancel_interaction()
	_event("attack_started",{"weapon":main_hand,"two_handed":two_handed,"attack_id":attack_id,"cost":cost})
	return true

func cancel_combat() -> void:
	phase="idle";phase_time=0;progress=0;_sweep_valid=false
	player.melee_busy=false;player.melee_speed_limit=99.0
	if is_instance_valid(trail):trail.clear()

func _sweep(base:Vector3,tip:Vector3) -> void:
	if not base.is_finite() or not tip.is_finite():return
	if not _sweep_valid:_last_base=base;_last_tip=tip;_sweep_valid=true
	var subdivisions:=clampi(ceili(maxf(tip.distance_to(_last_tip),base.distance_to(_last_base))/0.07),1,24)
	for i in range(subdivisions+1):
		var f:=float(i)/float(subdivisions)
		var from:=_last_base.lerp(base,f);var to:=_last_tip.lerp(tip,f)
		var hit:=_ray(from,to,11)
		if not hit.is_empty():
			var collider:Object=hit.collider
			if collider.has_method("receive_hit"):
				var id:=collider.get_instance_id()
				if not _already_hit.has(id) and can_world_hit(player.global_position+Vector3.UP*1.3,hit.position):
					if collider.receive_hit(int(_attack_spec.damage),attack_id,hit.position):
						_already_hit.append(id);hit_count+=1
						_event("hit",{"target":str(collider.name),"damage":_attack_spec.damage,"attack_id":attack_id})
						feedback.emit("%s 命中 · -%d"%[Catalog.DATA[main_hand].name,_attack_spec.damage])
			else:
				impact(hit.position,Color("ffb56a"));phase="recovery";phase_time=0;progress=0
				_event("world_contact",{"attack_id":attack_id});break
		# Along the tip path catches thin targets between physics samples.
		if i>0 and phase=="attack":
			var previous_tip:=_last_tip.lerp(tip,float(i-1)/float(subdivisions))
			var tip_hit:=_ray(previous_tip,to,11)
			if not tip_hit.is_empty() and tip_hit.collider.has_method("receive_hit"):
				var id:int=tip_hit.collider.get_instance_id()
				if not _already_hit.has(id) and can_world_hit(player.global_position+Vector3.UP*1.3,tip_hit.position):
					if tip_hit.collider.receive_hit(int(_attack_spec.damage),attack_id,tip_hit.position):
						_already_hit.append(id);hit_count+=1;_event("hit",{"target":str(tip_hit.collider.name),"damage":_attack_spec.damage,"attack_id":attack_id})
	trail.add_sample(tip,base)
	_last_base=base;_last_tip=tip

func _ray(from:Vector3,to:Vector3,mask:int) -> Dictionary:
	if from.distance_squared_to(to)<0.000001:return {}
	var query:=PhysicsRayQueryParameters3D.create(from,to,mask,[player.get_rid()])
	query.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(query)
func can_world_hit(from:Vector3,to:Vector3) -> bool:
	return _ray(from,to,3).is_empty()

func receive_attack(amount:int,source:Vector3,guard_force:=40.0) -> Dictionary:
	if amount<=0 or vitals.health<=0 or not player.input_enabled:return {"damage":0,"absorbed":0,"blocked":false}
	var toward:=source-player.global_position;toward.y=0
	var frontal:=toward.length()>0.01 and player.get_facing_forward().dot(toward.normalized())>=cos(deg_to_rad(65.0))
	var guarded:=phase=="block" and frontal and (main_hand!="" or off_hand=="shield")
	var absorbed:=0
	if guarded:
		var resistance:=0.65 if off_hand=="shield" else (0.8 if two_handed else 1.0)
		var cost:=guard_force*resistance
		if vitals.energy<cost:
			vitals._spend(cost);guard_break_count+=1;phase="stagger";phase_time=0;progress=0
			feedback.emit("防御崩解 · 体力耗尽");_event("guard_break",{})
		else:
			vitals._spend(cost)
			var ratio:=1.0 if off_hand=="shield" else (0.82 if two_handed else 0.60)
			if main_hand=="axe" and off_hand=="":ratio=0.72 if two_handed else 0.45
			if main_hand=="spear" and off_hand=="":ratio=0.55
			absorbed=mini(amount,roundi(amount*ratio));blocked_count+=1
			impact(player.global_position+Vector3.UP*1.3+player.get_facing_forward()*0.55,Color("8efbff"))
			feedback.emit("格挡 · 吸收 %d / %d"%[absorbed,amount]);_event("blocked",{"absorbed":absorbed,"incoming":amount,"shield":off_hand=="shield","two_handed":two_handed})
	var damage:=vitals.apply_combat_damage(amount-absorbed)
	last_damage=damage;last_absorbed=absorbed
	if not guarded:feedback.emit("训练命中 · -%d"%damage)
	return {"damage":damage,"absorbed":absorbed,"blocked":guarded and absorbed>0}

func impact(point:Vector3,color:Color) -> void:
	# Tiny deterministic ballistic meshes; Compatibility-friendly and bounded.
	for i in 6:
		var spark:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(0.018,0.018,0.075)
		spark.mesh=mesh;add_child(spark);spark.global_position=point
		var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=color;spark.material_override=mat
		var direction:=Vector3(cos(i*2.4),0.5+float(i%3)*0.3,sin(i*2.4)).normalized()
		var tween:=create_tween();tween.tween_property(spark,"global_position",point+direction*0.24,0.18);tween.parallel().tween_property(spark,"scale",Vector3.ONE*0.05,0.18);tween.tween_callback(spark.queue_free)

func _event(type:String,data:Dictionary) -> void:
	last_event=type
	data=data.duplicate();data["event"]=type;data["frame"]=Engine.get_physics_frames();combat_event.emit(data)

func _find(kind:String) -> int:
	for i in items.size():
		if items[i].kind==kind:return i
	return -1
func _free_cell(span:Vector2i,ignore:="") -> Vector2i:
	for y in Catalog.GRID_SIZE.y:
		for x in Catalog.GRID_SIZE.x:
			if can_place(ignore,Catalog.GRID,Vector2i(x,y),span):return Vector2i(x,y)
	return Vector2i(-1,-1)
func can_place(id:String,grid:int,cell:Vector2i,explicit_span:=Vector2i.ZERO) -> bool:
	if grid!=Catalog.GRID:return false
	var span:Vector2i=explicit_span
	if span==Vector2i.ZERO:
		var index:=_find(id)
		if index<0:return false
		span=items[index].span
	if cell.x<0 or cell.y<0 or cell.x+span.x>Catalog.GRID_SIZE.x or cell.y+span.y>Catalog.GRID_SIZE.y:return false
	var rect:=Rect2i(cell,span)
	for item in items:
		if item.id==id or item.equipped:continue
		if rect.intersects(Rect2i(item.cell,item.span)):return false
	return true
func can_pickup(item:Dictionary) -> bool:
	if item.is_empty() or item.get("taken",true):return false
	var kind:String=item.get("weapon","")
	return Catalog.DATA.has(kind) and _find(kind)<0 and _free_cell(Catalog.DATA[kind].span).x>=0
func pickup_from(item:Dictionary) -> bool:
	if not can_pickup(item):return false
	var kind:String=item.weapon;var data:Dictionary=Catalog.DATA[kind]
	items.append({"id":kind,"kind":kind,"name":data.name,"span":data.span,"grid":Catalog.GRID,"cell":_free_cell(data.span),"equipped":false})
	item.taken=true;item.visual.visible=false
	if kind=="shield":equip_weapon(kind)
	elif main_hand=="":equip_weapon(kind)
	feedback.emit("%s 已拾取 · 背包 %d×%d"%[data.name,data.span.x,data.span.y]);return true
func move_item(id:String,grid:int,cell:Vector2i) -> bool:
	var index:=_find(id)
	if index<0 or phase not in ["idle","block"] or not can_place(id,grid,cell):return false
	if items[index].equipped:
		if main_hand==id: main_hand="";two_handed=false
		if off_hand==id: off_hand=""
		items[index].equipped=false
	items[index].grid=grid;items[index].cell=cell
	cancel_combat();_update_pose();return true
func equip_weapon(kind:String) -> bool:
	if not Catalog.DATA.has(kind) or _find(kind)<0 or phase not in ["idle","block"] or vitals.health<=0:return false
	if kind=="shield":
		if off_hand=="shield":return stow_weapon("off")
		two_handed=false;off_hand="shield";items[_find(kind)].equipped=true;items[_find(kind)].grid=-1
	else:
		if kind==main_hand:return true
		# Transaction: new item frees its cells before old main weapon is stowed.
		var before:=items.duplicate(true);var old:=main_hand
		items[_find(kind)].equipped=true;items[_find(kind)].grid=-1
		if main_hand!="" and not stow_weapon("main"):
			items=before;main_hand=old;return false
		main_hand=kind;two_handed=false
	cancel_combat();_update_pose();feedback.emit(Catalog.DATA[kind].name+" · 已装备")
	return true
func stow_weapon(hand:="main") -> bool:
	if phase not in ["idle","block"]:return false
	var kind:=off_hand if hand=="off" else main_hand
	if kind=="":return true
	var index:=_find(kind);var cell:=_free_cell(items[index].span,kind)
	if cell.x<0:feedback.emit("武器背包空间不足");return false
	items[index].equipped=false;items[index].grid=Catalog.GRID;items[index].cell=cell
	if hand=="off":off_hand=""
	else:main_hand="";two_handed=false
	cancel_combat();_update_pose();return true
func toggle_grip() -> bool:
	if main_hand not in ["sword","axe"] or phase not in ["idle","block"]:
		if main_hand=="spear":feedback.emit("长矛限定单手握持")
		return false
	if not two_handed and off_hand=="shield" and not stow_weapon("off"):return false
	two_handed=not two_handed;cancel_combat();_update_pose()
	feedback.emit(Catalog.DATA[main_hand].name+(" · 双手握持" if two_handed else " · 单手握持"));return true
func get_state() -> Dictionary:
	return {"items":items.duplicate(true),"main_hand":main_hand,"off_hand":off_hand,"two_handed":two_handed,"phase":phase,"progress":progress,"obstructed":obstructed,"attack_id":attack_id,"hit_count":hit_count,"blocked_count":blocked_count,"guard_break_count":guard_break_count,"last_damage":last_damage,"last_absorbed":last_absorbed,"last_event":last_event,"grid":Catalog.GRID,"grid_size":Catalog.GRID_SIZE,"controls":"LMB 攻击 · RMB 格挡 · X 单/双手 · 1/2/3 选武器 · 4 盾 · F 收起 · T 格挡训练"}
func reset_for_run() -> void:
	items.clear();main_hand="";off_hand="";two_handed=false;obstructed=false;pose.blocked_pose=false;attack_id=0;hit_count=0;blocked_count=0;guard_break_count=0
	_release_latch=true;cancel_combat();_update_pose()
	for item in targets:item.taken=false;item.visual.visible=true
	for target in training_targets:target.armed=false;target.reset_target()
