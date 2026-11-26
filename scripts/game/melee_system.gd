extends Node3D
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
## Melee authority: inventory, finite attacks, stamina, guard cones, swept hits.
signal feedback(message: String)
signal combat_event(event: Dictionary)
const Catalog = preload("res://scripts/game/melee_catalog.gd")
const WeaponVisual = preload("res://scripts/game/melee_visual.gd")
const Trail = preload("res://scripts/game/melee_trail.gd")
const Target = preload("res://scripts/game/melee_target.gd")
const SPAWNS := {"sword":Vector3(-2.0,0,15.2),"axe":Vector3(-5.1,0,15.2),"spear":Vector3(-8.2,0,15.2),"shield":Vector3(-11.3,0,15.2)}
# Seconds of local contact hold / release. Heavier cuts resist longer, while
# the spear retains its crisp thrust. These never change the unopposed swing.
const CONTACT_RESPONSE := {
	"sword":Vector2(0.065,0.055),
	"axe":Vector2(0.060,0.085),
	"spear":Vector2(0.035,0.055)}
const CONTACT_RELEASE_SPEED := 0.35
# One input buys one following cut, never an unbounded attack queue. The
# lifetime follows the same local clock as the swing, so contact cannot eat
# a valid press while the visible attack is held.
const INSPECTION_DURATION := 2.4
const ATTACK_BUFFER_SECONDS := 1.0
const COMBO_RECOVERY_LINK := 0.18
const COMBO_STROKES := 2
var mission: Node3D
var player: PlayerController
var vitals: FieldVitals
var pose: SkeletonModifier3D
var targets: Array[Dictionary] = []
var items: Array[Dictionary] = []
var main_hand := ""
var off_hand := ""
# Retained for old integrations only. Shared-grip mode no longer exists.
var two_handed: bool:
	get: return false
	set(_value): pass
var dual_wield: bool:
	get: return false
var attack_hand := "r"
var combo_from_index := 0
var _buffered_hand := ""
var phase := "idle"
var progress := 0.0
var phase_time := 0.0
var attack_id := 0
var combo_index := 0
var combo_chained := false
var combo_from_progress := 0.0
var _attack_buffer_remaining := 0.0
# One deliberate press may wait for real dual-hilt acquisition. It is not a
# combo and owns neither an attack ID nor stamina until the arms are ready.
var _draw_attack_pending := false
var _draw_attack_hand := ""
var _combo_interrupted := false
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
var _off_attack_held := false
var _off_attack_press_pending := false
var _attack_press_pending := false
var trail: MeshInstance3D
var training_targets: Array[StaticBody3D] = []
var obstructed := false
var _hitstop_remaining := 0.0
var _contact_release_duration := 0.0
var _contact_release_elapsed := 0.0
var contact_feedback_count := 0
var last_contact := Vector3.ZERO
var inspecting := false
var inspection_time := 0.0
var inspection_hand := "main"

func _ready() -> void:
	mission=get_parent();player=mission.player;vitals=mission.get_node("FieldVitals")
	player.collision_mask |= 8
	pose=player.get_node("Model").melee_pose
	for action in [["weapon_sword",KEY_1],["weapon_axe",KEY_2],["weapon_spear",KEY_3],["weapon_shield",KEY_4],["weapon_stow",KEY_F],["training_toggle",KEY_T],["weapon_inspect",KEY_I],["shield_inspect",KEY_O]]:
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
	_build_range_guidance()
	var controls:=mission.get_node("FieldControls")
	controls.menu_changed.connect(_on_menu_changed)
	_update_pose()

func _build_range_guidance() -> void:
	# Flush floor markings and wall lettering only: do not change movement,
	# camera clearance, pickup reach or any of the original collision surfaces.
	var ink:=StandardMaterial3D.new();ink.albedo_color=Color("d6ded9");ink.roughness=1.0
	for x in [3.2,7.5]:
		for z in [12.0,13.0,14.0,15.0]:
			var mark:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(2.0,0.006,0.035)
			mark.mesh=mesh;mark.material_override=ink;mark.position=Vector3(x,0.006,z);add_child(mark)
	for text_and_pos in [
		["01 / WEAPON PICKUP",Vector3(-6.5,3.8,16.70)],
		["E  PICK UP   ·   1 / 2 / 3  EQUIP   ·   4  SHIELD",Vector3(-6.5,3.15,16.70)],
		["02 / HUMANOID RANGE",Vector3(5.35,3.8,16.70)],
		["LMB  ATTACK   ·   RMB  GUARD   ·   I / O  INSPECT",Vector3(5.35,3.15,16.70)]]:
		var label:=Label3D.new();label.text=text_and_pos[0];label.position=text_and_pos[1]
		label.rotation.y=PI;label.font_size=36;label.pixel_size=0.007;label.outline_size=0
		label.modulate=Color("34464b");add_child(label)

func _create_pickup(kind:String,pos:Vector3) -> void:
	var body:=Node3D.new();body.name="weapon_"+kind;add_child(body);body.position=pos
	var visual:Node3D=WeaponVisual.build_pickup("sword" if kind=="sword_off" else kind);body.add_child(visual)
	var tag:=Label3D.new();tag.text=Catalog.DATA[kind].name+"\nE · "+str(Catalog.DATA[kind].span.x)+"×"+str(Catalog.DATA[kind].span.y)
	tag.font=load("res://assets/ui/NotoSansSC.otf") if ResourceLoader.exists("res://assets/ui/NotoSansSC.otf") else null
	tag.position=Vector3(0,1.0,0);tag.font_size=34;tag.pixel_size=0.005;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;body.add_child(tag)
	targets.append({"id":"weapon_"+kind,"kind":"weapon","weapon":kind,"label":"拾取 · "+str(Catalog.DATA[kind].name),"point":pos+Vector3.UP*0.35,"body":body,"visual":body,"taken":false})

func _firearm_active() -> bool:
	return is_instance_valid(mission) and is_instance_valid(mission.get("firearm")) and mission.firearm.equipped

func _unhandled_input(event:InputEvent) -> void:
	if event.is_echo() or not _can_act() or _pickup_motion().is_busy():return
	# A press and release can both arrive between physics ticks. Preserve one
	# physical press without treating that same held state as another press.
	if _firearm_active() and (event.is_action_pressed("weapon_inspect") or event.is_action_pressed("shield_inspect") or event.is_action_pressed("melee_attack")):return
	if event.is_action_pressed("weapon_inspect"):
		request_inspection("main");return
	if event.is_action_pressed("shield_inspect"):
		request_inspection("off");return
	if event.is_action_pressed("melee_attack"):
		if not _release_latch:_attack_press_pending=true
		return
	for kind in Catalog.KINDS:
		if event.is_action_pressed("weapon_"+kind):equip_weapon(kind);return
	if event.is_action_pressed("weapon_stow"):
		stow_weapon("main");stow_weapon("off")
	elif event.is_action_pressed("training_toggle") and training_targets.size()>1:
		var rig:Node3D=training_targets[1];rig.armed=not rig.armed;rig.clock=0.0;rig._update_label()
		feedback.emit("格挡训练器 "+("已启用 · 每 2.1 秒攻击" if rig.armed else "已关闭"))

func _on_menu_changed(_open:bool) -> void:
	cancel_combat()
	_release_latch=true
	_attack_held=Input.is_action_pressed("melee_attack")
	_off_attack_held=false

func _can_act() -> bool:
	return player.input_enabled and vitals.health>0 and not mission.completed and player.state==PlayerController.State.GROUND and player.is_on_floor() and not player.is_pushing and not Input.is_action_pressed("interact")

func _dual_combat_ready() -> bool:
	if not dual_wield:return true
	if not is_instance_valid(pose):return false
	# Endpoint-only collision probes retain their isolated authority contract.
	# The real modifier always supplies this accessor and fails closed after
	# equipment reset, before the first rendered acquisition pose.
	return not pose.has_method("is_dual_combat_ready") or pose.is_dual_combat_ready()

func _clear_draw_attack() -> void:
	_draw_attack_pending=false;_draw_attack_hand=""

func _physics_process(delta:float) -> void:
	if _firearm_active():
		cancel_combat();_update_pose();return
	var attack_down:=Input.is_action_pressed("melee_attack")
	var attack_edge:=(attack_down and not _attack_held) or _attack_press_pending
	var off_attack_down:=false
	var off_attack_edge:=(off_attack_down and not _off_attack_held) or _off_attack_press_pending
	_off_attack_held=off_attack_down
	_off_attack_press_pending=false
	_attack_press_pending=false
	_attack_held=attack_down
	if _release_latch:
		if not attack_down and not off_attack_down and not Input.is_action_pressed("aim"):_release_latch=false
		else:attack_edge=false;off_attack_edge=false
	if vitals.health<=0 or mission.completed or player.state!=PlayerController.State.GROUND:
		_pickup_motion().reset()
	if not _can_act():
		cancel_combat();_update_pose();return
	if _pickup_motion().is_busy():
		cancel_combat();_update_pose();return
	_update_inspection(delta)
	_update_clearance()
	if obstructed:_clear_draw_attack()
	# Simultaneous presses resolve to one deliberate left stroke, never two
	# stamina charges or an invisible second hitbox in the same frame.
	if off_attack_edge and not _release_latch:request_attack("l")
	elif attack_edge and not _release_latch:request_attack()
	if _draw_attack_pending and _dual_combat_ready():
		var requested_hand:=_draw_attack_hand
		_clear_draw_attack()
		if dual_wield and phase=="idle":_start_attack(1 if requested_hand=="l" else 0)
	var wants_guard:=Input.is_action_pressed("aim") and not _release_latch and (main_hand!="" or off_hand!="") and _dual_combat_ready()
	if phase in ["idle","block"]:
		if wants_guard and vitals.energy>0:
			if phase!="block":phase="block";phase_time=0.0;_guard_time=0.0
			_guard_time+=delta
			vitals._spend(delta*(5.0 if off_hand=="shield" else 8.0))
		else:
			phase="idle";phase_time=0.0
	else:
		# Body, arms and weapon all consume this one contact-aware phase clock.
		# Player movement, physics and camera continue at their normal rate.
		var animation_delta:=_contact_animation_delta(delta)
		_attack_buffer_remaining=maxf(0.0,_attack_buffer_remaining-animation_delta)
		phase_time+=animation_delta
		var duration:=_phase_duration()
		progress=clampf(phase_time/duration,0,1)
		var linked:=false
		if phase=="recovery" and progress>=COMBO_RECOVERY_LINK and _attack_buffer_remaining>0.0:
			# Recheck stamina/authority at consumption, not just at the press.
			# Failure consumes the request and finishes this cut normally.
			_attack_buffer_remaining=0.0
			if _supports_combo():linked=_start_attack(_next_combo(_buffered_hand),true,progress)
		if not linked and phase_time>=duration:
			phase_time=0;progress=0
			match phase:
				"windup":phase="attack";_sweep_valid=false
				"attack":phase="recovery";_sweep_valid=false
				_:
					phase="idle";_clear_combo()
	_update_pose()
	player.melee_busy=phase in ["windup","attack","recovery","block","stagger"]
	player.melee_speed_limit=1.25 if phase=="block" else (1.7 if player.melee_busy else 99.0)
	if phase=="attack" and is_instance_valid(pose):
		# Pose modifier updates once per rendered animation frame. Sweeps include
		# previous pose and interpolate intermediate blade segments, never deal DPS.
		_sweep(pose.get_weapon_base_world(attack_hand),pose.get_weapon_tip_world(attack_hand))
	else:_sweep_valid=false

func _inspection_moving() -> bool:
	return Input.get_vector("move_left","move_right","move_forward","move_back").length()>0.05 or Vector2(player.velocity.x,player.velocity.z).length()>0.2

func request_inspection(hand:="main") -> bool:
	if _firearm_active():return false
	if _pickup_motion().is_busy():return false
	if hand not in ["main","off"] or not _can_act() or phase!="idle" or _inspection_moving() or player.is_crouched or _release_latch:return false
	if (hand=="main" and main_hand=="") or (hand=="off" and off_hand!="shield"):return false
	if inspecting:return false # Holding/repeated presses cannot restart the clock.
	inspecting=true;inspection_time=0.0;inspection_hand=hand
	_update_pose()
	feedback.emit("查看盾牌 · O" if hand=="off" else "查看武器 · I")
	return true

func cancel_inspection() -> void:
	inspecting=false;inspection_time=0.0
	if is_instance_valid(pose):pose.inspection_progress=-1.0

func _update_inspection(delta:float) -> void:
	if not inspecting:return
	if phase!="idle" or _inspection_moving() or Input.is_action_pressed("aim") or player.is_crouched:
		cancel_inspection();return
	inspection_time+=maxf(0.0,delta)
	if inspection_time>=INSPECTION_DURATION:cancel_inspection()

func _phase_duration() -> float:
	if phase=="stagger":return 0.75
	return maxf(0.01,float(_attack_spec.get(phase,0.1)))

func _update_pose() -> void:
	if not is_instance_valid(pose):return
	var enabled:=vitals.health>0 and player.state==PlayerController.State.GROUND and not player.is_pushing
	if _firearm_active():
		pose.set_combat_state("",false,false,"idle",0.0,false,false)
		return
	pose.inspection_progress=inspection_time/INSPECTION_DURATION if inspecting else -1.0
	pose.inspection_hand=inspection_hand
	pose.set_combat_state(main_hand,false,off_hand=="shield",phase,progress,enabled,vitals.health>0,combo_index,combo_chained,combo_from_progress,dual_wield,attack_hand,combo_from_index)

func _update_clearance() -> void:
	if main_hand=="" or not is_instance_valid(pose):
		obstructed=false
		if is_instance_valid(pose):pose.blocked_pose=false
		return
	if phase not in ["idle","block"]:return
	var segments:Array=[]
	if pose.has_method("get_clearance_segments_world"):
		segments=pose.get_clearance_segments_world()
	else:segments=[pose.get_clearance_segment_world()]
	obstructed=false
	for segment in segments:
		if segment.size()<2 or segment[0]==Vector3.ZERO:continue
		if not can_world_hit(player.global_position+Vector3.UP*1.3,segment[0]) or not can_world_hit(segment[0],segment[1]):
			obstructed=true;break
	pose.blocked_pose=obstructed

func _supports_combo() -> bool:
	return main_hand in ["sword","axe"]

func _next_combo(requested_hand:="") -> int:
	if not dual_wield:return (combo_index+1)%COMBO_STROKES
	var next:=(combo_index+1)%4
	# Explicit left/right input still alternates A/B for repeated same-hand
	# requests. Empty input follows the authored R/L/R/L sequence.
	if requested_hand=="l" and next%2==0:next=(next+1)%4
	elif requested_hand=="r" and next%2==1:next=(next+1)%4
	return next

func request_attack(requested_hand:="") -> bool:
	if _firearm_active():return false
	if _pickup_motion().is_busy():return false
	cancel_inspection()
	if requested_hand not in ["","r","l"]:return false
	if requested_hand=="l" and not dual_wield:return false
	if not _can_act() or main_hand=="" or _release_latch or _draw_attack_pending:return false
	if phase=="idle" and not _dual_combat_ready():
		if obstructed:feedback.emit("武器前方受阻 · 后退再攻击");return false
		if vitals.energy<float(Catalog.DATA[main_hand].cost):
			feedback.emit("体力不足 · 无法攻击");return false
		_draw_attack_pending=true;_draw_attack_hand=requested_hand
		return true
	if phase!="idle":
		if not _supports_combo() or _combo_interrupted or phase not in ["windup","attack","recovery"] or _attack_buffer_remaining>0.0:return false
		if vitals.energy<float(Catalog.DATA[main_hand].cost):
			feedback.emit("体力不足 · 无法衔接攻击");return false
		_attack_buffer_remaining=ATTACK_BUFFER_SECONDS;_buffered_hand=requested_hand
		return true
	return _start_attack(1 if requested_hand=="l" else 0)

func _start_attack(next_combo:=0,chained:=false,from_progress:=0.0) -> bool:
	if not _can_act() or main_hand=="" or _release_latch or not _dual_combat_ready():return false
	# The blade selected for a stroke must still be a separately owned item.
	if dual_wield and (_find("sword")<0 or _find("sword_off")<0):return false
	if obstructed:feedback.emit("武器前方受阻 · 后退再攻击");return false
	var data:Dictionary=Catalog.DATA[main_hand]
	var cost:=float(data.cost)
	if vitals.energy<cost:feedback.emit("体力不足 · 无法攻击");return false
	vitals._spend(cost)
	_attack_spec={"windup":data.windup,"attack":data.active,"recovery":data.recovery,"damage":data.damage}
	combo_from_index=combo_index
	combo_index=next_combo%(4 if dual_wield else COMBO_STROKES)
	attack_hand="l" if dual_wield and combo_index%2==1 else "r"
	combo_chained=chained;combo_from_progress=from_progress;_combo_interrupted=false
	_attack_buffer_remaining=0.0;_buffered_hand="";_clear_draw_attack()
	attack_id+=1;_already_hit.clear();phase="windup";phase_time=0;progress=0;_sweep_valid=false
	_hitstop_remaining=0.0;_contact_release_duration=0.0;_contact_release_elapsed=0.0
	if is_instance_valid(trail):
		trail.clear()
		trail.color=Color(0.78,0.90,1.0,0.52) if main_hand=="sword" else Color(0.20,0.86,1.0,0.7)
		trail.lifetime=0.10 if main_hand=="sword" else 0.18
		trail.width_fraction=0.16 if main_hand=="sword" else 0.22
	mission.cancel_interaction()
	_event("attack_started",{"weapon":"sword_off" if attack_hand=="l" else main_hand,"two_handed":false,"dual_wield":dual_wield,"attack_hand":attack_hand,"attack_id":attack_id,"cost":cost,"combo_index":combo_index,"combo_from_index":combo_from_index,"chained":combo_chained})
	return true

func _clear_combo() -> void:
	_attack_buffer_remaining=0.0;_buffered_hand="";combo_index=0;combo_from_index=0;attack_hand="r";combo_chained=false;combo_from_progress=0.0;_combo_interrupted=false

func cancel_combat() -> void:
	cancel_inspection()
	_attack_press_pending=false;_off_attack_press_pending=false
	_clear_draw_attack()
	_clear_combo()
	phase="idle";phase_time=0;progress=0;_sweep_valid=false;_hitstop_remaining=0.0
	_contact_release_duration=0.0;_contact_release_elapsed=0.0
	player.melee_busy=false;player.melee_speed_limit=99.0
	if is_instance_valid(trail):trail.clear()

func _sweep(base:Vector3,tip:Vector3) -> void:
	if not _dual_combat_ready():_sweep_valid=false;return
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
					if _deliver_target_hit(collider,hit,to-from):
						_already_hit.append(id);hit_count+=1
						_contact_feedback(hit.position)
						_event("hit",{"target":str(collider.name),"damage":_attack_spec.damage,"attack_id":attack_id,"attack_hand":attack_hand,"weapon":"sword_off" if attack_hand=="l" else main_hand})
						feedback.emit("%s 命中 · -%d"%[Catalog.DATA[main_hand].name,_attack_spec.damage])
			else:
				impact(hit.position,Color("ffb56a"));phase="recovery";phase_time=0;progress=0;_attack_buffer_remaining=0.0;_combo_interrupted=true
				_event("world_contact",{"attack_id":attack_id,"attack_hand":attack_hand});break
		# Along the tip path catches thin targets between physics samples.
		if i>0 and phase=="attack":
			var previous_tip:=_last_tip.lerp(tip,float(i-1)/float(subdivisions))
			var tip_hit:=_ray(previous_tip,to,11)
			if not tip_hit.is_empty() and tip_hit.collider.has_method("receive_hit"):
				var id:int=tip_hit.collider.get_instance_id()
				if not _already_hit.has(id) and can_world_hit(player.global_position+Vector3.UP*1.3,tip_hit.position):
					if _deliver_target_hit(tip_hit.collider,tip_hit,to-previous_tip):
						_already_hit.append(id);hit_count+=1;_contact_feedback(tip_hit.position);_event("hit",{"target":str(tip_hit.collider.name),"damage":_attack_spec.damage,"attack_id":attack_id,"attack_hand":attack_hand,"weapon":"sword_off" if attack_hand=="l" else main_hand})
	trail.add_sample(tip,base)
	_last_base=base;_last_tip=tip

func _deliver_target_hit(collider:Object,hit:Dictionary,direction:Vector3) -> bool:
	if collider.has_method("receive_melee_hit"):
		return collider.receive_melee_hit(int(_attack_spec.damage),attack_id,hit.position,{"weapon":main_hand,"shape_index":int(hit.get("shape",-1)),"direction":direction})
	return collider.receive_hit(int(_attack_spec.damage),attack_id,hit.position)

func _contact_feedback(point:Vector3) -> void:
	# Visual-only feedback after an accepted sweep. No sound per user request.
	var response:Vector2=CONTACT_RESPONSE.get(main_hand,CONTACT_RESPONSE.sword)
	_hitstop_remaining=maxf(_hitstop_remaining,response.x)
	_contact_release_duration=response.y;_contact_release_elapsed=0.0
	contact_feedback_count+=1;last_contact=point

func _contact_animation_delta(delta:float) -> float:
	var available:=maxf(0.0,delta)
	var held:=minf(available,_hitstop_remaining)
	_hitstop_remaining=maxf(0.0,_hitstop_remaining-held)
	available-=held
	if available<=0.0 or _contact_release_duration<=0.0:return available
	# Integrate a smooth speed ramp exactly rather than multiplying by the
	# end-of-frame speed. Contact duration is identical at 30/60/120 Hz.
	var release_step:=minf(available,_contact_release_duration-_contact_release_elapsed)
	var a:=clampf(_contact_release_elapsed/_contact_release_duration,0.0,1.0)
	var b:=clampf((_contact_release_elapsed+release_step)/_contact_release_duration,0.0,1.0)
	var integral_a:=a*a*a-0.5*a*a*a*a
	var integral_b:=b*b*b-0.5*b*b*b*b
	var released:=CONTACT_RELEASE_SPEED*release_step+(1.0-CONTACT_RELEASE_SPEED)*_contact_release_duration*(integral_b-integral_a)
	_contact_release_elapsed+=release_step
	if _contact_release_elapsed>=_contact_release_duration-0.000001:
		_contact_release_duration=0.0;_contact_release_elapsed=0.0
	return available-release_step+released

func _ray(from:Vector3,to:Vector3,mask:int) -> Dictionary:
	if from.distance_squared_to(to)<0.000001:return {}
	var query:=PhysicsRayQueryParameters3D.create(from,to,mask,[player.get_rid()])
	query.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(query)
func can_world_hit(from:Vector3,to:Vector3) -> bool:
	return _ray(from,to,3).is_empty()

func receive_attack(amount:int,source:Vector3,guard_force:=40.0,training_hit:=false) -> Dictionary:
	if amount<=0 or vitals.health<=0 or not player.input_enabled:return {"damage":0,"absorbed":0,"blocked":false}
	var toward:=source-player.global_position;toward.y=0
	var frontal:=toward.length()>0.01 and player.get_facing_forward().dot(toward.normalized())>=cos(deg_to_rad(65.0))
	var guarded:=phase=="block" and frontal and (main_hand!="" or off_hand=="shield") and _dual_combat_ready() and (not dual_wield or _can_act())
	var absorbed:=0
	if guarded:
		var resistance:=0.65 if off_hand=="shield" else 1.0
		var cost:=guard_force*resistance
		if vitals.energy<cost:
			vitals._spend(cost);guard_break_count+=1;phase="stagger";phase_time=0;progress=0
			feedback.emit("防御崩解 · 体力耗尽");_event("guard_break",{})
		else:
			vitals._spend(cost)
			var ratio:=1.0 if off_hand=="shield" else 0.60
			if main_hand=="axe" and off_hand=="":ratio=0.45
			if main_hand=="spear" and off_hand=="":ratio=0.55
			absorbed=mini(amount,roundi(amount*ratio));blocked_count+=1
			impact(player.global_position+Vector3.UP*1.3+player.get_facing_forward()*0.55,Color("8efbff"))
			feedback.emit("格挡 · 吸收 %d / %d"%[absorbed,amount]);_event("blocked",{"absorbed":absorbed,"incoming":amount,"shield":off_hand=="shield","two_handed":false,"dual_wield":dual_wield})
	var damage:=vitals.apply_combat_damage(amount-absorbed)
	last_damage=damage;last_absorbed=absorbed
	if not guarded:
		feedback.emit(("训练命中 · -%d" if training_hit else "受到伤害 · -%d")%damage)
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
func _pickup_motion() -> WeaponPickupMotion:
	return player.get_node("Model").pickup_motion
func cancel_pickup_motion() -> void:
	_pickup_motion().cancel()
func can_reach_pickup(item:Dictionary) -> bool:
	if item.is_empty() or not is_instance_valid(item.get("body")):return false
	var motion:=_pickup_motion()
	if motion.mode in ["lift","cancel"] or not player.is_on_floor() or player.state!=PlayerController.State.GROUND or player.is_crouched or player.is_pushing or phase not in ["idle"]:return false
	if Input.get_vector("move_left","move_right","move_forward","move_back").length()>0.05 or player.get_horizontal_speed()>0.2:return false
	var local:Vector3=player.get_node("Model").skeleton.global_transform.affine_inverse()*item.body.global_position
	# Bound the advertised reach to the verified planted-foot envelope.
	# Millimetre tolerance absorbs model/root float rounding at the edge.
	return local.z>=0.299 and local.z<=0.801 and absf(local.x)<=0.251
func preview_pickup(item:Dictionary,p:float) -> void:
	if _firearm_active() and not mission.firearm.unequip(true):
		cancel_pickup_motion();return
	cancel_inspection()
	_pickup_motion().begin_preview(item,p)
func pickup_contact_ready() -> bool:
	return _pickup_motion().contact_ready
func can_pickup(item:Dictionary) -> bool:
	if item.is_empty() or item.get("taken",true):return false
	var kind:String=item.get("weapon","")
	if not Catalog.DATA.has(kind) or _find(kind)>=0:return false
	if _firearm_active():
		# Pickup animation must first pack the actual rifle. Preview cannot
		# run concurrently with a held rifle when its larger footprint is blocked.
		var before:=items.duplicate(true)
		var stowed:=_stow_record(mission.firearm.equipped_item_id())
		var fits:bool=stowed and _free_cell(Catalog.DATA[kind].span).x>=0
		items=before
		return fits
	return _free_cell(Catalog.DATA[kind].span).x>=0
func pickup_from(item:Dictionary,animated:=false) -> bool:
	if not can_pickup(item):return false
	if animated and not pickup_contact_ready():return false
	var kind:String=item.weapon;var data:Dictionary=Catalog.DATA[kind]
	var before:=items.duplicate(true)
	items.append({"id":kind,"kind":kind,"name":data.name,"span":data.span,"grid":Catalog.GRID,"cell":_free_cell(data.span),"equipped":false})
	var equipped:=true
	if kind=="shield":equipped=equip_weapon(kind)
	elif kind!="sword_off" and (main_hand=="" or animated):equipped=equip_weapon(kind)
	if animated and not equipped:
		items=before;cancel_pickup_motion();return false
	item.taken=true;item.visual.visible=false
	if animated:_pickup_motion().acquire()
	feedback.emit("%s 已拾取 · 背包 %d×%d"%[data.name,data.span.x,data.span.y]);return true
# Equipment changes plan against an isolated manifest. No partial stow,
# duplicate equipped item or intermediate pose leaks when the bag is full.
func _stow_record(kind:String) -> bool:
	if kind=="":return true
	var index:=_find(kind)
	if index<0:return false
	var cell:=_free_cell(items[index].span,kind)
	if cell.x<0:return false
	items[index].equipped=false;items[index].grid=Catalog.GRID;items[index].cell=cell
	return true

func _equipment_changed() -> void:
	cancel_combat();obstructed=false
	if is_instance_valid(pose):pose.blocked_pose=false
	_update_pose()

func inventory_move_locked() -> bool:
	return is_instance_valid(mission) and is_instance_valid(mission.get("firearm")) and mission.firearm.holstering

func move_item(id:String,grid:int,cell:Vector2i) -> bool:
	if inventory_move_locked():return false
	if _firearm_active() and id==mission.firearm.equipped_item_id():
		if not can_place(id,grid,cell):return false
		mission.firearm.unequip(false,true)
		if mission.firearm.holstering:mission.firearm.pending_inventory_move={"grid":grid,"cell":cell}
		return false
	var index:=_find(id)
	if index<0 or phase not in ["idle","block"] or not can_place(id,grid,cell):return false
	var before:=items.duplicate(true)
	# Reserve the requested cells before finding room for a dependent offhand.
	items[index].equipped=false;items[index].grid=grid;items[index].cell=cell
	if main_hand==id and off_hand=="sword_off":
		if not _stow_record(off_hand):items=before;feedback.emit("武器背包空间不足");return false
		off_hand=""
	if main_hand==id:main_hand=""
	if off_hand==id:off_hand=""
	if _firearm_active() and id==mission.firearm.equipped_item_id():mission.firearm._deactivate()
	_equipment_changed();return true

func equip_weapon(kind:String) -> bool:
	if is_instance_valid(mission.firearm) and mission.firearm.holstering:return false
	if FirearmItem.supports(kind):return is_instance_valid(mission.firearm) and mission.firearm.equip(true,kind)
	cancel_inspection()
	if not Catalog.DATA.has(kind) or _find(kind)<0 or phase not in ["idle","block"] or vitals.health<=0:return false
	if _firearm_active():
		mission.firearm.unequip(false,true)
		if mission.firearm.holstering:mission.firearm.pending_equipment=kind
		return false
	if kind=="sword_off" and main_hand!="sword":
		feedback.emit("副手剑需搭配主手剑 · 先按 1 装备主手剑");return false
	var to_off:=kind in ["shield","sword_off"]
	if to_off and off_hand==kind:return stow_weapon("off")
	if not to_off and main_hand==kind:
		if _firearm_active():mission.firearm.unequip()
		return true
	var before:=items.duplicate(true)
	# Incoming item frees its actual footprint before outgoing items are packed.
	items[_find(kind)].equipped=true;items[_find(kind)].grid=-1
	var outgoing:Array[String]=[]
	if _firearm_active():outgoing.append(mission.firearm.equipped_item_id())
	if to_off:outgoing.append(off_hand)
	else:
		outgoing.append(main_hand)
		if off_hand=="sword_off":outgoing.append(off_hand)
	for old in outgoing:
		if not _stow_record(old):
			items=before;feedback.emit("武器背包空间不足");return false
	if to_off:off_hand=kind
	else:
		main_hand=kind
		if off_hand=="sword_off":off_hand=""
	if _firearm_active():mission.firearm._deactivate()
	_equipment_changed();feedback.emit(Catalog.DATA[kind].name+" · 已装备")
	return true

func stow_weapon(hand:="main", from_inventory:=false) -> bool:
	if hand=="main" and _firearm_active():return mission.firearm.unequip(false,from_inventory)
	cancel_inspection()
	if hand not in ["main","off"] or phase not in ["idle","block"]:return false
	var kind:=off_hand if hand=="off" else main_hand
	if kind=="":return true
	var before:=items.duplicate(true)
	if not _stow_record(kind) or (hand=="main" and off_hand=="sword_off" and not _stow_record(off_hand)):
		items=before;feedback.emit("武器背包空间不足");return false
	if hand=="off":off_hand=""
	else:
		main_hand=""
		if off_hand=="sword_off":off_hand=""
	_equipment_changed();return true

func toggle_grip() -> bool:
	# Historical callers cannot re-enable retired dual equipment.
	return false

func get_state() -> Dictionary:
	return {"items":items.duplicate(true),"inventory_move_locked":inventory_move_locked(),"main_hand":mission.firearm.equipped_item_id() if _firearm_active() else main_hand,"off_hand":off_hand,"two_handed":false,"dual_wield":dual_wield,"phase":phase,"progress":progress,"obstructed":obstructed,"attack_id":attack_id,"combo_index":combo_index,"combo_from_index":combo_from_index,"attack_hand":attack_hand,"combo_chained":combo_chained,"attack_buffered":_attack_buffer_remaining>0.0 or _draw_attack_pending,"draw_attack_buffered":_draw_attack_pending,"hit_count":hit_count,"blocked_count":blocked_count,"guard_break_count":guard_break_count,"last_damage":last_damage,"last_absorbed":last_absorbed,"last_event":last_event,"grid":Catalog.GRID,"grid_size":Catalog.GRID_SIZE,"controls":"LMB 连击 · RMB 格挡 · 1/2/3 主手 · 4 盾 · I 查看武器 · O 查看盾 · F 收起 · T 训练"}
func reset_for_run() -> void:
	_pickup_motion().reset()
	items.clear();main_hand="";off_hand="";two_handed=false;obstructed=false;pose.blocked_pose=false;attack_id=0;hit_count=0;blocked_count=0;guard_break_count=0
	_release_latch=true;cancel_combat();_update_pose()
	for item in targets:item.taken=false;item.visual.visible=true
	for target in training_targets:target.armed=false;target.reset_target()
