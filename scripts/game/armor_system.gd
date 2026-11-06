extends Node3D
## Nine independent armor slots. World interaction still belongs to FieldRun.
signal feedback(message: String)
const Catalog = preload("res://scripts/game/armor_catalog.gd")
const Visual = preload("res://scripts/game/armor_visual.gd")
# Chest aliases preserve prior code/tests and the existing first two pickup IDs.
const MAX_DURABILITY := 180
const ABSORPTION := 0.4
const RESPAWN_SECONDS := 25.0
const SPAWNS := [Vector3(2.7,0,9.0), Vector3(8.9,1.5,-5.0)]
const EXTRA_SPAWNS := {
	"helmet":Vector3(5.8,0,12.2),"shoulder_l":Vector3(8.5,0,12.2),"shoulder_r":Vector3(11.2,0,12.2),
	"glove_l":Vector3(5.8,0,8.2),"glove_r":Vector3(8.5,0,8.2),"belt":Vector3(11.2,0,8.2),
	"legs":Vector3(-5.5,0,12.2),"boots":Vector3(-8.5,0,12.2)}
var targets: Array[Dictionary] = []
var equipment: Dictionary = {}
var visuals: Dictionary = {}
var selected_slot := "chest"
var equipped: bool:
	get: return bool(equipment.get("chest",{}).get("equipped",false))
	set(value):
		if equipment.has("chest"): equipment.chest.equipped=value
var durability: int:
	get: return int(equipment.get("chest",{}).get("durability",0))
	set(value):
		if equipment.has("chest"): equipment.chest.durability=value
var mesh_root: Node3D
var mission: Node3D
var _serial := 0

func _ready() -> void:
	mission = get_parent()
	mission._ensure_action("drop_armor", KEY_G)
	var skeleton: Skeleton3D = mission.player.get_node("Model").skeleton
	for slot in Catalog.SLOTS:
		equipment[slot] = {"equipped":false,"durability":0}
		var visual: Node3D = Visual.create_slot_equipped(skeleton,slot)
		visual.visible = false
		visuals[slot] = visual
	mesh_root = visuals.chest
	for i in SPAWNS.size(): _create_pickup("armor_%d" % i,SPAWNS[i],MAX_DURABILITY,true,"chest")
	for slot in EXTRA_SPAWNS:
		_create_pickup("armor_"+slot,EXTRA_SPAWNS[slot],int(Catalog.DATA[slot].max_durability),true,slot)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("drop_armor") and not event.is_echo():
		if mission.player.input_enabled and mission._character_can_act() and not mission.completed: drop_equipped(selected_slot)

func _physics_process(delta: float) -> void:
	for item in targets:
		if item.taken and item.respawns:
			item.remaining = maxf(0.0,float(item.remaining)-delta)
			if item.remaining <= 0:
				item.taken = false
				item.visual.visible = true
				item.durability = Catalog.DATA[item.slot].max_durability
		elif not item.taken and not item.respawns: item.remaining -= delta
	for i in range(targets.size()-1,-1,-1):
		if not targets[i].respawns and (targets[i].taken or targets[i].remaining <= 0):
			targets[i].body.queue_free()
			targets.remove_at(i)

func _create_pickup(id: String, pos: Vector3, value: int, respawns: bool, slot := "chest") -> Dictionary:
	if not Catalog.DATA.has(slot): return {}
	var body := Node3D.new()
	body.name = id
	add_child(body)
	body.position = pos
	var visual: Node3D = Visual.create_slot_pickup(slot)
	body.add_child(visual)
	var item := {"id":id,"kind":"armor","slot":slot,"label":"拾取并装备 · "+str(Catalog.DATA[slot].name),"point":pos+Vector3(0,0.25,0),"body":body,"visual":visual,"taken":false,"durability":value,"respawns":respawns,"remaining":90.0}
	targets.append(item)
	return item

func can_equip(item: Dictionary) -> bool:
	if item.is_empty() or bool(item.get("taken",true)): return false
	var slot: String = item.get("slot","chest")
	if not equipment.has(slot): return false
	return not equipment[slot].equipped or int(item.durability)>int(equipment[slot].durability)

func equip_from(item: Dictionary) -> bool:
	if not can_equip(item): return false
	# Only FieldRun invokes this after revalidating reach, visibility and health.
	var slot: String = item.get("slot","chest")
	equipment[slot].equipped = true
	equipment[slot].durability = clampi(int(item.durability),0,int(Catalog.DATA[slot].max_durability))
	visuals[slot].visible = true
	selected_slot = slot
	item.taken = true
	item.visual.visible = false
	item.remaining = RESPAWN_SECONDS
	feedback.emit("%s已装备 · 耐久 %d/%d" % [Catalog.DATA[slot].name,equipment[slot].durability,Catalog.DATA[slot].max_durability])
	return true

func set_selected_slot(slot: String) -> void:
	if Catalog.DATA.has(slot): selected_slot = slot

func drop_equipped(slot := "chest") -> bool:
	if not equipment.has(slot) or not equipment[slot].equipped or not mission._character_can_act(): return false
	if not mission.player.is_on_floor():
		feedback.emit("落地后才能卸下护甲")
		return false
	var pos: Vector3 = mission.player.global_position
	var ray := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*0.4,pos-Vector3.UP*0.8,1,[mission.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return false
	_serial += 1
	_create_pickup("armor_drop_%d" % _serial,hit.position,int(equipment[slot].durability),false,slot)
	equipment[slot].equipped = false
	equipment[slot].durability = 0
	visuals[slot].visible = false
	mission.cancel_interaction()
	feedback.emit("%s已卸下 · 可重新拾取" % Catalog.DATA[slot].name)
	return true

func absorb_damage(amount: int) -> int:
	# Shared fall-damage protection, NOT hit-location armor. Never invent headshots.
	if amount<=0: return 0
	var active_ratio := 0.0
	for slot in Catalog.SLOTS:
		if equipment[slot].equipped and int(equipment[slot].durability)>0: active_ratio += float(Catalog.DATA[slot].absorption)
	var budget := mini(amount,roundi(amount*active_ratio))
	var absorbed := 0
	for slot in Catalog.SLOTS:
		var item: Dictionary = equipment[slot]
		if not item.equipped or int(item.durability)<=0: continue
		var share := mini(int(item.durability),roundi(float(amount)*float(Catalog.DATA[slot].absorption)))
		share = mini(share,budget-absorbed)
		item.durability -= share
		absorbed += share
		if item.durability == 0: feedback.emit("%s耐久耗尽 · 仍穿戴，不再减伤" % Catalog.DATA[slot].name)
	return absorbed

func get_state() -> Dictionary:
	var slots := {}
	var count := 0
	var total := 0
	var capacity := 0
	var ratio := 0.0
	for slot in Catalog.SLOTS:
		var entry: Dictionary = Catalog.DATA[slot]
		var item: Dictionary = equipment.get(slot,{"equipped":false,"durability":0})
		slots[slot] = {"equipped":item.equipped,"name":entry.name,"durability":item.durability,"max_durability":entry.max_durability,"absorption":entry.absorption,"broken":item.equipped and item.durability==0}
		if item.equipped:
			count += 1
			total += item.durability
			capacity += entry.max_durability
			if item.durability>0: ratio += entry.absorption
	var result: Dictionary = slots.chest.duplicate()
	result.merge({"slots":slots,"equipped_count":count,"total_durability":total,"total_max_durability":capacity,"total_absorption":ratio,"selected_slot":selected_slot,"respawn_seconds":RESPAWN_SECONDS,"damage_scope":"shared_fall_damage_only"})
	return result

func reset_for_run() -> void:
	selected_slot = "chest"
	for slot in Catalog.SLOTS:
		equipment[slot].equipped = false
		equipment[slot].durability = 0
		visuals[slot].visible = false
	for i in range(targets.size()-1,-1,-1):
		var item := targets[i]
		if not item.respawns:
			item.body.queue_free()
			targets.remove_at(i)
		else:
			item.taken = false
			item.durability = Catalog.DATA[item.slot].max_durability
			item.remaining = 0.0
			item.visual.visible = true
