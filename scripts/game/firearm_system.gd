extends Node3D
## Rifle authority; ownership is an item in the shared weapon backpack.
## Finite ammo and atomic reload; camera selection is rechecked from real muzzle.
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
const PrismQuery = preload("res://scripts/game/prism_fan_query.gd")
const PrismVisual = preload("res://scripts/game/prism_fan_visual.gd")
const PRISM_DAMAGE := 55
const Effects = preload("res://scripts/game/rifle_effects.gd")
var effects:Node3D
var _queued_shot:=false
var _prepare_time:=0.0
var _queue_time:=0.0
const Dynamics = preload("res://scripts/game/rifle_dynamics.gd")
var dynamics = Dynamics.new()
var spread_rng := RandomNumberGenerator.new()
var last_spread_degrees := 0.0
var last_shot_direction := Vector3.FORWARD
var last_view_direction := Vector3.FORWARD
var _last_look := Vector2.ZERO
var _look_valid := false
const CAPACITY := 24
const INITIAL_RESERVE := 96
const SHOT_INTERVAL := 0.15
const RELOAD_SECONDS := 3.40
const DAMAGE := 80
const MAX_RANGE := 80.0
const SHOT_SOUND = preload("res://assets/audio/rifle-gun-shot-02.wav")
var shot_audio: AudioStreamPlayer3D
var audio_shots_played := 0
var mission:Node3D
var player:PlayerController
var melee:Node3D
var pose:SkeletonModifier3D
const ITEM_SPAN := FirearmItem.SPAN
var targets:Array[Dictionary]=[]
var holstering:=false
var holster_time:=0.0
var pending_equipment:=""
var pending_inventory_move:Dictionary={}
var equipped:=false
var _active_id := FirearmItem.ID
var _stored_ammo: Dictionary = {}
var _charge := 0.0
var _charge_consumed := false
var _pulse_fire_authorized := false
var ammo:=CAPACITY
var reserve:=INITIAL_RESERVE
var reloading:=false
var reload_time:=0.0
var cooldown:=0.0
var recoil:=0.0
var shot_age:=10.0
var shots_fired:=0
var hit_count:=0
var shot_serial:=1000000
var last_hit:Dictionary={}
var last_prism_hit_ids: Array[int] = []
var last_shot_origin:=Vector3.ZERO
var last_shot_end:=Vector3.ZERO
var release_latch:=false
var _attack_held:=false
var _press_pending:=false
var hud:Control
var readout:Label

func _ready() -> void:
	spread_rng.randomize()
	effects=Effects.new();effects.name="RifleEffects";add_child(effects)
	mission=get_parent();player=mission.player;melee=mission.melee
	pose=player.get_node("Model").firearm_pose
	mission._ensure_action("weapon_rifle",FirearmItem.HOTKEY)
	mission._ensure_action("firearm_reload",KEY_R)
	mission.get_node("FieldControls").menu_changed.connect(_on_menu)
	_build_hud()
	_create_pickup()
	var label:=Label3D.new();label.text="训练区";label.position=Vector3(-0.4,3.2,16.7)
	label.rotation.y=PI;label.font_size=28;label.pixel_size=0.006;label.outline_size=0;label.modulate=Color("34464b");add_child(label)

func _build_hud() -> void:
	var layer:=CanvasLayer.new();layer.name="FirearmHUD";layer.layer=4;add_child(layer)
	hud=Control.new();hud.name="RifleReadout";hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(hud)
	readout=Label.new();readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;readout.add_theme_font_size_override("font_size",17)
	readout.add_theme_color_override("font_color",Color("e2e8e3"));readout.add_theme_color_override("font_shadow_color",Color(0.05,0.07,0.08,1));readout.add_theme_constant_override("shadow_offset_x",1);readout.add_theme_constant_override("shadow_offset_y",1)
	readout.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT);readout.position=Vector2(-410,-115);readout.size=Vector2(380,82);hud.add_child(readout);readout.hide()
	hud.draw.connect(func():
		if equipped:
			var c:=hud.size*0.5;var ink:=Color("dce8dd")
			var camera:Camera3D=player.get_node("CameraRig").get_camera()
			var focal:=hud.size.y*0.5/tan(deg_to_rad(camera.fov)*0.5)
			var gap:=maxf(3.0,tan(deg_to_rad(current_spread_degrees()))*focal)
			for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:hud.draw_line(c+d*gap,c+d*(gap+5),ink,1.0))

func _input(event:InputEvent) -> void:
	if event.is_echo():return
	# R keeps the old reset shortcut everywhere except the equipped rifle.
	# Consume it before PlayerController._unhandled_input, including in menus.
	if equipped and event.is_action_pressed("firearm_reload"):
		if _can_act():request_reload()
		get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent) -> void:
	if event.is_echo() or not player.input_enabled:return
	if event.is_action_pressed("weapon_rifle"):
		if equipped_item_id()==FirearmItem.ID:unequip()
		else:equip()
		return
	if not equipped:return
	if event.is_action_pressed("weapon_stow"):unequip();return
	if event.is_action_pressed("melee_attack") and not release_latch:_press_pending=true

func _can_act() -> bool:
	return not holstering and player.input_enabled and melee.vitals.health>0 and not mission.completed and player.state==PlayerController.State.GROUND and player.is_on_floor() and not player.is_pushing and not Input.is_action_pressed("interact") and not player.get_node("Model").pickup_motion.is_busy()

func owns_rifle() -> bool:
	return melee._find(FirearmItem.ID) >= 0

func _is_pulse() -> bool:
	return _active_id == FirearmItem.PULSE_ID

func _is_prism() -> bool:
	return _active_id == FirearmItem.PRISM_ID

func _is_rifle() -> bool:
	return _active_id == FirearmItem.ID

func _capacity() -> int:
	return FirearmItem.PRISM_CAPACITY if _is_prism() else FirearmItem.PULSE_CAPACITY if _is_pulse() else CAPACITY

func _reload_seconds() -> float:
	return FirearmItem.PRISM_RELOAD if _is_prism() else FirearmItem.PULSE_RELOAD if _is_pulse() else RELOAD_SECONDS

func _default_reserve() -> int:
	return FirearmItem.PRISM_RESERVE if _is_prism() else FirearmItem.PULSE_RESERVE if _is_pulse() else INITIAL_RESERVE

func add_pulse_pickup(at: Vector3) -> void:
	for item in targets:
		if item.id == FirearmItem.PULSE_ID:return
	var body := StaticBody3D.new()
	body.name="PulseProjectorPickup";body.position=at+Vector3.UP*0.13
	body.collision_layer=2;body.collision_mask=0;add_child(body)
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(0.45,0.26,0.75)
	shape.shape=box;body.add_child(shape)
	var visual:Node3D=preload("res://scripts/game/pulse_projector_visual.gd").build()
	visual.rotation.z=PI*0.5;body.add_child(visual)
	targets.append({"id":FirearmItem.PULSE_ID,"kind":FirearmItem.PULSE_ID,
		"label":FirearmItem.PULSE_NAME,"point":body.global_position,"body":body,"visual":visual,"taken":false})

func add_prism_pickup(at: Vector3) -> void:
	for item in targets:
		if item.id == FirearmItem.PRISM_ID:return
	var body := StaticBody3D.new()
	body.name="PrismFanPickup";body.position=at+Vector3.UP*0.13
	body.collision_layer=2;body.collision_mask=0;add_child(body)
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(0.38,0.26,0.66)
	shape.shape=box;body.add_child(shape)
	var visual:=PrismVisual.build(true)
	visual.position.z=0.29;visual.rotation.z=PI*0.5;body.add_child(visual)
	targets.append({"id":FirearmItem.PRISM_ID,"kind":FirearmItem.PRISM_ID,
		"label":FirearmItem.PRISM_NAME,"point":body.global_position,"body":body,"visual":visual,"taken":false})

func _create_pickup() -> void:
	# Shared mission placement is overridden only when a mission supplies it.
	# No automatic pickup or rifle grant on equip.
	var position:Vector3=Vector3(1.0,0.0,15.2)
	if mission.has_method("rifle_pickup_position"):
		position=mission.rifle_pickup_position()
	elif mission.scene_file_path != "res://scenes/field_run.tscn":
		return # Other maps must provide a validated placement, never whitebox coordinates.
	var body:=StaticBody3D.new();body.name="RiflePickup";body.position=position+Vector3.UP*0.13
	body.collision_layer=2;body.collision_mask=0;add_child(body)
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(0.45,0.26,1.0);shape.shape=box;body.add_child(shape)
	var visual:Node3D=preload("res://scripts/game/firearm_visual.gd").build();visual.rotation.z=PI*0.5;body.add_child(visual)
	targets.append({"id":FirearmItem.ID,"kind":FirearmItem.ID,"label":FirearmItem.NAME+" · 按住 E 拾取","point":body.global_position,"body":body,"visual":visual,"taken":false})

func can_pickup(item:Dictionary) -> bool:
	var id := str(item.get("id",""))
	return FirearmItem.supports(id) and targets.has(item) and not item.taken and melee._find(id)<0 and melee._free_cell(FirearmItem.item_span(id)).x>=0

func pickup_from(item:Dictionary) -> bool:
	# Mission rechecks distance/visibility immediately before this atomic commit.
	if not can_pickup(item):return false
	var id := str(item.id)
	_pack_pickup_record(item)
	melee.feedback.emit(FirearmItem.NAME+"已入背包 · "+FirearmItem.SLOT+" 装备" if id==FirearmItem.ID else FirearmItem.item_name(id)+"已入背包")
	return true

func issue_recovered_pulse() -> bool:
	# World adapter checks the durable entitlement and current sortie before this.
	# Keep the ground pickup on any failure, and do not emit a pickup event.
	for item in targets:
		if item.id == FirearmItem.PULSE_ID and can_pickup(item):
			_pack_pickup_record(item)
			return true
	return false

func _pack_pickup_record(item: Dictionary) -> void:
	var id := str(item.id)
	var span := FirearmItem.item_span(id)
	var cell:Vector2i=melee._free_cell(span)
	melee.items.append({"id":id,"kind":id,"name":FirearmItem.item_name(id),"span":span,"grid":melee.Catalog.GRID,"cell":cell,"equipped":false})
	item.taken=true;item.visual.hide();item.body.collision_layer=0

func equip(from_inventory:=false, id:=FirearmItem.ID) -> bool:
	if not FirearmItem.supports(id):return false
	if melee._find(id)<0:
		melee.feedback.emit(("此地图尚未配置步枪拾取点" if targets.is_empty() else "先拾取训练步枪") if id==FirearmItem.ID else "先拾取"+FirearmItem.item_name(id))
		return false
	if holstering:return false
	if equipped:
		if _active_id == id:return true
		unequip(false,from_inventory)
		if holstering:pending_equipment=id
		return false
	if (not from_inventory and not _can_act()) or melee.phase not in ["idle","block"] or melee.vitals.health<=0 or mission.completed:return false
	var before:Array[Dictionary]=melee.items.duplicate(true)
	var index:int=melee._find(id)
	melee.items[index].equipped=true;melee.items[index].grid=-1
	for kind in [melee.main_hand,melee.off_hand]:
		if not melee._stow_record(kind):
			melee.items=before;melee.feedback.emit("武器背包空间不足");return false
	melee.main_hand="";melee.off_hand=""
	pose.abort_stow()
	if _active_id != id:
		_stored_ammo[_active_id]=Vector2i(ammo,reserve)
		_active_id=id
		var stored:Vector2i=_stored_ammo.get(id, Vector2i(_capacity(),_default_reserve()))
		ammo=stored.x;reserve=stored.y
	pose.set_ranged_shell(_active_id)
	melee.cancel_combat();equipped=true;release_latch=Input.is_action_pressed("melee_attack")
	_press_pending=false;melee._update_pose();_sync_pose()
	melee.feedback.emit(FirearmItem.item_name(id)+" · 已装备")
	return true

func unequip(allow_interact:=false,allow_menu:=false) -> bool:
	if not equipped:return true
	if holstering:return false
	# Preflight without changing inventory: the final transfer remains atomic.
	var before:Array[Dictionary]=melee.items.duplicate(true)
	var fits:bool=melee._stow_record(_active_id)
	melee.items=before
	if not fits:
		melee.feedback.emit("武器背包空间不足");return false
	if (not player.input_enabled and not allow_menu) or melee.vitals.health<=0 or mission.completed or player.state!=PlayerController.State.GROUND or not player.is_on_floor() or player.is_pushing:return false
	if player.get_node("Model").pickup_motion.is_busy():return false
	if not allow_interact and Input.is_action_pressed("interact"):return false
	holstering=true;holster_time=0.0
	pose.begin_stow();cancel()
	return false # callers must wait before starting another hand-owned action

func _deactivate() -> void:
	holstering=false;holster_time=0.0;pending_equipment="";pending_inventory_move.clear();pose.abort_stow()
	equipped=false;cancel();player.melee_busy=false;player.melee_speed_limit=99.0
	pose.equipped=false;pose.weapon.visible=false
	melee._release_latch=true;melee._update_pose()

func cancel() -> void:
	reloading=false;reload_time=0.0;recoil=0.0;shot_age=10.0;_press_pending=false
	_charge=0.0;_pulse_fire_authorized=false
	dynamics.clear();_look_valid=false;_queued_shot=false;_prepare_time=0.0;_queue_time=0.0
	release_latch=true
	pose.clear_transients()
	if is_instance_valid(shot_audio):shot_audio.stop()

func _on_menu(_open:bool) -> void:
	cancel();hud.visible=false

func request_reload() -> bool:
	if not equipped or not _can_act() or reloading or ammo>=_capacity() or reserve<=0:return false
	reloading=true;reload_time=0.0;_press_pending=false;_queued_shot=false;recoil=0.0;pose.flash_time=0.0
	pose.reload_empty=ammo==0
	_charge=0.0;_pulse_fire_authorized=false
	if not _is_rifle():release_latch=true
	dynamics.clear()
	return true

func _physics_process(delta:float) -> void:
	if holstering:
		if melee.vitals.health<=0 or mission.completed:
			_deactivate();return
		# Menus/focus loss pause the same action; no inventory mutation while paused.
		if not player.input_enabled:return
		if player.state!=PlayerController.State.GROUND or player.is_pushing:
			holstering=false;pending_equipment="";pending_inventory_move.clear();pose.abort_stow();_sync_pose();return
		player.melee_busy=true;player.melee_speed_limit=1.4
		holster_time=minf(holster_time+delta,pose.Stow.DURATION)
		pose.stow_time=holster_time
		if holster_time>=pose.Stow.DURATION:
			if melee._stow_record(_active_id):
				var stowed_id:=_active_id
				var next_equipment:=pending_equipment
				var next_move:=pending_inventory_move.duplicate()
				_deactivate();pose.back_stowed=true;pose.weapon.visible=true
				melee.feedback.emit(FirearmItem.item_name(stowed_id)+"已收起")
				if not next_equipment.is_empty():melee.equip_weapon(next_equipment)
				if not next_move.is_empty() and not melee.move_item(stowed_id,next_move.grid,next_move.cell):melee.feedback.emit(("步枪" if stowed_id==FirearmItem.ID else FirearmItem.item_name(stowed_id))+"已收起，原目标格已被占用")
			else:
				holstering=false;pending_equipment="";pending_inventory_move.clear();pose.abort_stow();_sync_pose()
				melee.feedback.emit("武器背包空间不足，未收起"+("步枪" if _is_rifle() else FirearmItem.item_name(_active_id)))
		return
	var rig:CameraRig=player.get_node("CameraRig")
	var look:=Vector2(rig.yaw,rig.pitch)
	var angular_speed:=0.0
	if _look_valid and delta>0.0:
		angular_speed=Vector2(wrapf(look.x-_last_look.x,-PI,PI),look.y-_last_look.y).length()/delta
	_last_look=look;_look_valid=true
	dynamics.advance(delta,equipped and _can_act() and not reloading and rig.is_focusing(),angular_speed)
	_prepare_time=maxf(0.0,_prepare_time-delta)
	_queue_time=maxf(0.0,_queue_time-delta)
	if _queue_time<=0.0 or reloading or ammo<=0:_queued_shot=false
	shot_age=minf(10.0,shot_age+delta)
	cooldown=maxf(0.0,cooldown-delta)
	recoil=move_toward(recoil,0.0,delta*8.0)
	var down:=Input.is_action_pressed("melee_attack")
	var edge:=(down and not _attack_held) or _press_pending
	_attack_held=down;_press_pending=false
	if release_latch:
		if not down:release_latch=false
		else:edge=false
	if equipped:
		if _is_rifle() and edge and not release_latch and not reloading and ammo>0:
			_queued_shot=true;_queue_time=0.35
		if not _can_act():cancel()
		else:
			# Carrying the rifle does not imply aiming. Only active handling locks
			# the body to the view and suppresses sprint; idle carry uses original jog/sprint.
			player.melee_busy=reloading or rig.is_focusing() or down or edge or _queued_shot or _prepare_time>0.0 or shot_age<0.30
			player.melee_speed_limit=2.4 if reloading else (3.6 if player.melee_busy else 99.0)
			if reloading:
				reload_time+=delta
				if reload_time>=_reload_seconds():
					# Only completed, still-authorized reloads transfer ammunition.
					var transfer:=mini(_capacity()-ammo,reserve);ammo+=transfer;reserve-=transfer
					if _is_rifle():pose.finish_reload()
					reloading=false;reload_time=0.0
			elif _is_pulse():_advance_pulse(delta,down)
			elif _is_prism():
				if edge and not release_latch:_fire_prism()
			elif (down or edge or _queued_shot) and not release_latch:request_fire()
	_sync_pose()

func _advance_pulse(delta: float, down: bool) -> void:
	if not down:
		_charge=0.0;_charge_consumed=false
		return
	if release_latch or _charge_consumed or ammo<=0 or cooldown>0.00001:return
	_charge=minf(FirearmItem.PULSE_CHARGE+0.35,_charge+delta)
	if _charge < FirearmItem.PULSE_CHARGE:return
	_pulse_fire_authorized=true
	var fired:=request_fire()
	_pulse_fire_authorized=false
	if fired or _charge>=FirearmItem.PULSE_CHARGE+0.35:
		_charge=0.0;_charge_consumed=true

func _process(_delta:float) -> void:
	hud.visible=equipped and player.input_enabled and melee.vitals.health>0 and not mission.completed
	# Ammo and reload progress live in the compact Field HUD; no duplicate text overlay.
	readout.text=""
	hud.queue_redraw()

func _sync_pose() -> void:
	pose.equipped=equipped;pose.usable=equipped and _can_act()
	pose.reload_progress=reload_time/RELOAD_SECONDS if reloading and _is_rifle() else -1.0
	pose.recoil=recoil;pose.shot_age=shot_age
	pose.recoil_gun=dynamics.gun.x;pose.recoil_chest=dynamics.chest.x;pose.recoil_hips=dynamics.hips.x
	pose.precision_focus=dynamics.focus
	var camera:=player.get_node("CameraRig") as CameraRig
	camera.firearm_equipped=equipped
	pose.aim_pitch=camera.pitch
	pose.aiming=camera.is_focusing()
	pose.fire_requested=_queued_shot or _prepare_time>0.0 or (Input.is_action_pressed("melee_attack") and not release_latch)
	pose.sprinting=player.is_sprinting

func _fire_prism() -> bool:
	if not _is_prism() or not equipped or not _can_act() or player.is_sprinting or reloading or cooldown>0.00001 or ammo<=0 or release_latch or not pose.pose_ready:
		return false
	var camera:Camera3D=player.get_node("CameraRig").get_camera()
	var origin:Vector3=pose.muzzle_world
	var view:Vector3=-camera.global_basis.z.normalized()
	if not origin.is_finite() or not view.is_finite() or view.is_zero_approx():return false
	ammo-=1;shots_fired+=1;shot_serial+=1;cooldown=0.32
	shot_age=0.0;pose.shot_age=0.0
	last_spread_degrees=0.0
	last_view_direction=view;last_shot_direction=view
	last_shot_origin=origin;last_shot_end=origin+view*PrismQuery.RANGE
	last_hit={};last_prism_hit_ids.clear()
	var cover:=_ray(pose.shoulder_world,origin,3)
	if not cover.is_empty():
		last_hit=cover
		last_shot_end=cover.position
		melee.impact(cover.position,PrismVisual.TINT)
		return true
	var excluded:Array[RID]=[player.get_rid()]
	for contact in PrismQuery.contacts(get_world_3d().direct_space_state,origin,view,excluded):
		var target:Object=contact.collider
		if not is_instance_valid(target):continue
		var direction:Vector3=(contact.position-origin).normalized()
		if target.receive_hit(PRISM_DAMAGE,shot_serial,contact.position,{"weapon":_active_id,"direction":direction,"shape_index":int(contact.shape)}):
			hit_count+=1
			last_prism_hit_ids.append(target.get_instance_id())
			if last_hit.is_empty():last_hit=contact
	PrismVisual.emit_fan(effects,origin,view,PrismQuery.RANGE,PrismQuery.HALF_ANGLE)
	return true

func request_fire() -> bool:
	if _is_prism():return false # only a fresh sampled input edge admits a fan
	if _is_pulse() and not _pulse_fire_authorized:return false
	if not equipped or not _can_act() or reloading or cooldown>0.00001 or ammo<=0 or release_latch or not pose.pose_ready:return false
	var camera:Camera3D=player.get_node("CameraRig").get_camera()
	var origin:Vector3=pose.muzzle_world
	var from:=camera.global_position;var view_direction:Vector3=-camera.global_basis.z
	var direction:=view_direction
	# Wait for the actual held barrel to face the selected view after turns.
	# A trigger starts a short visible raise, never emits from low-ready.
	_prepare_time=0.30
	pose.fire_requested=true
	if player.is_sprinting or pose.firing_level<0.98 and not pose.aiming:return false
	if pose.muzzle_direction.dot(direction)<cos(deg_to_rad(4.0)):return false
	_queued_shot=false
	last_spread_degrees=current_spread_degrees()
	direction=Dynamics.sample_cone(view_direction,deg_to_rad(last_spread_degrees),spread_rng)
	last_view_direction=view_direction;last_shot_direction=direction
	ammo-=1;shots_fired+=1;shot_serial+=1;cooldown=0.48 if _is_pulse() else SHOT_INTERVAL
	dynamics.fire()
	recoil=minf(1.0,recoil+0.72);shot_age=0.0;pose.shot_age=0.0;pose.pulse()
	if not _is_pulse():effects.eject_case(pose.weapon.get_node("EjectionPort").global_transform,player.velocity)
	var camera_hit:=_ray(from,from+direction*MAX_RANGE,11)
	var aim:Vector3=camera_hit.position if not camera_hit.is_empty() else from+direction*MAX_RANGE
	# Never shoot back toward a camera-selected point behind the gun.
	if (aim-origin).dot(direction)<0.10:aim=origin+direction*MAX_RANGE
	last_hit=resolve_shot(origin,aim)
	if _is_pulse():
		melee.impact(origin,Color("#6ec9f1"))
	else:
		_play_shot_audio(origin)
	return true

func current_spread_degrees() -> float:
	return dynamics.spread_degrees(Vector2(player.velocity.x,player.velocity.z).length(),player.is_crouched)

func _ray(from:Vector3,to:Vector3,mask:int) -> Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(from,to,mask,[player.get_rid()]);query.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(query)

func resolve_shot(origin:Vector3,aim:Vector3) -> Dictionary:
	# Shoulder-to-muzzle cover check also catches a barrel already through a wall.
	var chest:Vector3=pose.shoulder_world
	var cover:=_ray(chest,origin,3)
	var ray_direction:=(aim-origin).normalized()
	var hit:Dictionary=cover if not cover.is_empty() else _ray(origin,origin+ray_direction*minf(MAX_RANGE,origin.distance_to(aim)+0.03),11)
	last_shot_origin=origin;last_shot_end=hit.position if not hit.is_empty() else origin+ray_direction*MAX_RANGE
	if not hit.is_empty():
		var target:Object=hit.get("collider")
		if target.has_method("receive_hit") and cover.is_empty():
			if target.receive_hit(100 if _is_pulse() else DAMAGE,shot_serial,hit.position,{"weapon":_active_id,"direction":ray_direction,"shape_index":int(hit.get("shape",-1))}):hit_count+=1
		else:melee.impact(hit.position,Color("f2c17a"))
	return hit

func reset_for_run() -> void:
	_deactivate()
	for id in FirearmItem.ITEM_IDS:
		var index:int=melee._find(id)
		if index>=0:melee.items.remove_at(index)
	_active_id=FirearmItem.ID;_stored_ammo.clear();_charge_consumed=false
	pose.set_ranged_shell(FirearmItem.ID)
	for target in targets:target.taken=false;target.visual.show();target.body.collision_layer=2
	effects.clear();ammo=CAPACITY;reserve=INITIAL_RESERVE;shots_fired=0;hit_count=0;last_prism_hit_ids.clear();cooldown=0.0;cancel()

func equipped_item_id() -> String:
	return _active_id if equipped else ""

func hud_snapshot() -> Dictionary:
	var id := equipped_item_id()
	if id.is_empty():
		return {"item_id":"","ammo":0,"reserve":0,"capacity":0,"reloading":false,"reload_ratio":0.0}
	return {"item_id":id,"ammo":ammo,"reserve":reserve,"capacity":_capacity(),
		"reloading":reloading,"reload_ratio":clampf(reload_time / _reload_seconds(),0.0,1.0),
		"charging":_charge>0.0,"charge_ratio":clampf(_charge/FirearmItem.PULSE_CHARGE,0.0,1.0)}

func get_state() -> Dictionary:
	return {"spread_degrees":current_spread_degrees(),"last_spread_degrees":last_spread_degrees,"precision_focus":dynamics.focus,"bloom":dynamics.bloom,"turn_load":dynamics.turn_load,"shot_direction":last_shot_direction,"view_direction":last_view_direction,"equipped":equipped,"ammo":ammo,"reserve":reserve,"reloading":reloading,"reload_progress":reload_time/_reload_seconds(),"shots":shots_fired,"shot_id":shot_serial,"hits":hit_count,"recoil":recoil,"cooldown":cooldown,"pose":pose.debug_state()}

func _play_shot_audio(origin: Vector3) -> void:
	# One reusable emitter, bounded polyphony. Only accepted shots emit audio.
	# Gain leaves headroom for overlapping tails; no unrelated melee/UI sounds.
	if not is_instance_valid(shot_audio):
		shot_audio = AudioStreamPlayer3D.new()
		shot_audio.name = "RifleShotAudio"
		shot_audio.stream = SHOT_SOUND
		shot_audio.max_polyphony = 10
		shot_audio.volume_db = -20.0
		shot_audio.unit_size = 6.0
		shot_audio.max_distance = 85.0
		add_child(shot_audio)
	shot_audio.global_position = origin
	shot_audio.play()
	audio_shots_played += 1
