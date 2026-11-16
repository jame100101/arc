class_name FieldVitals
extends Node
## Live character data. Fall armor and melee guard are distinct damage paths.
signal stats_changed(state: Dictionary)
signal feedback(message: String)
@export var player_path := NodePath("../Player")
@export_range(1,100000,1) var max_health := 1350
@export_range(1.0,100000.0,1.0) var max_energy := 275.0
@export_range(1,999,1) var profile_level := 1
@export var sprint_drain_per_second := 65.0
@export var recovery_per_second := 55.0
@export var recovery_delay := 0.8
@export var jump_cost := 18.0
@export var roll_cost := 38.0
@export var traverse_cost := 18.0
@export var fall_damage_threshold := 6.5
@export var fall_damage_scale := 80.0
var health := 1350
var energy := 275.0
var exhausted := false
var regenerating := false
var _since_spend := 0.0
var player: PlayerController

func _ready() -> void:
	add_to_group("field_vitals")
	player = get_node_or_null(player_path) as PlayerController
	if player != null:
		player.landed.connect(_on_landed)
		player.jumped.connect(_on_jumped)
		player.state_changed.connect(_on_state_changed)
	reset_for_run()

func _physics_process(delta: float) -> void:
	if player == null: return
	regenerating = false
	if health <= 0:
		_sync_gates()
		return
	_since_spend += delta
	if player.input_enabled and player.state == PlayerController.State.GROUND and player.is_sprinting and Input.is_action_pressed("sprint") and player.move_velocity.length() > 0.3:
		_spend(sprint_drain_per_second*delta)
	elif _since_spend >= recovery_delay and energy < max_energy:
		energy = minf(max_energy,energy+recovery_per_second*delta)
		regenerating = true
	if exhausted and energy >= max_energy*0.2:
		exhausted = false
		feedback.emit("体力已恢复 · 可以疾跑")
	_sync_gates()
	stats_changed.emit(get_state())

func _spend(amount: float) -> void:
	if health <= 0: return
	energy = maxf(0.0,energy-amount)
	_since_spend = 0.0
	if energy <= 0.0 and not exhausted:
		exhausted = true
		if player != null: player.vitals_can_sprint = false
		feedback.emit("体力耗尽 · 疾跑暂不可用")
	_sync_gates()

func _on_jumped(_kind: String) -> void:
	_spend(jump_cost)

func _on_state_changed(_old: int, current: int) -> void:
	if current == PlayerController.State.ROLL: _spend(roll_cost)
	elif current == PlayerController.State.TRAVERSE: _spend(traverse_cost)

func _on_landed(impact: float, severity: int) -> void:
	# Landing-roll severity0 already represents the controller's impact mitigation.
	if health <= 0 or severity <= 0 or impact <= fall_damage_threshold: return
	var damage := maxi(1,roundi((impact-fall_damage_threshold)*fall_damage_scale))
	var absorbed := 0
	var equipment := get_parent().get_node_or_null("FieldArmor")
	if equipment != null: absorbed = equipment.absorb_damage(damage)
	damage = mini(health,damage-absorbed)
	health = maxi(0,health-damage)
	feedback.emit(("跌落受伤 -%d · 护甲吸收 %d" % [damage,absorbed]) if absorbed > 0 else "跌落受伤 -%d" % damage)
	if health == 0:
		player.input_enabled = false
		player.vitals_can_sprint = false
		var mission := get_tree().get_first_node_in_group("mission")
		if mission != null:
			mission.cancel_interaction()
			mission.extraction = 0.0
		feedback.emit("无法行动 · Esc 重新部署")
	_sync_gates()
	stats_changed.emit(get_state())

func reset_for_run() -> void:
	health = max_health
	energy = max_energy
	exhausted = false
	regenerating = false
	_since_spend = 0.0
	if player != null:
		player.vitals_can_sprint = true
		var controls := get_tree().get_first_node_in_group("field_controls")
		if controls != null:
			controls._player_was_enabled = true
			player.input_enabled = not controls.menu_open
		else: player.input_enabled = true
	_sync_gates()
	stats_changed.emit(get_state())

func _sync_gates() -> void:
	if player == null: return
	if health <= 0: player.input_enabled = false
	player.vitals_can_sprint = health > 0 and energy > 0 and not exhausted
	player.vitals_can_jump = health > 0 and energy >= maxf(jump_cost,traverse_cost)
	player.vitals_can_roll = health > 0 and energy >= roll_cost

func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.input_enabled or health <= 0: return
	if event.is_echo(): return
	if event.is_action_pressed("jump") and not player.vitals_can_jump:
		feedback.emit("体力不足 · 暂不能跳跃或翻越")
	elif event.is_action_pressed("roll") and not player.vitals_can_roll:
		feedback.emit("体力不足 · 暂不能翻滚")

func get_state() -> Dictionary:
	return {"health":health,"max_health":max_health,"energy":energy,"max_energy":max_energy,"level":profile_level,"alive":health>0,"exhausted":exhausted,"regenerating":regenerating}

## Melee guard handles its own directional absorption. Current armor remains
## fall protection only; do not silently invent localized combat armor.
func apply_combat_damage(amount: int) -> int:
	# Dead actors must not re-trigger death side effects.
	if health <= 0: return 0
	var applied := mini(health,maxi(0,amount))
	health -= applied
	if health <= 0:
		player.input_enabled = false
		var mission := get_tree().get_first_node_in_group("mission")
		if mission != null:
			mission.cancel_interaction()
			mission.extraction = 0.0
		feedback.emit("无法行动 · Esc 重新部署")
	_sync_gates()
	stats_changed.emit(get_state())
	return applied
