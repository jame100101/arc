extends SceneTree
## Synthetic collision contract. This is not authored Ridge encounter proof.
const Fan = preload("res://scripts/game/prism_fan_query.gd")
const Item = preload("res://scripts/game/firearm_item.gd")
var failures := 0
var passed := 0
class Receiver extends StaticBody3D:
	func receive_hit(_amount:int,_serial:int,_point:Vector3,_context:Dictionary = {}) -> bool:
		return true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var clear := _target(world, Vector3(-1.3, 1.0, -3.4))
	_shape(clear, Vector3(0.05,0.14,0), Vector3(0.35,0.48,0.35))
	var hidden := _target(world, Vector3(1.25, 1.0, -4.1))
	var beyond := _target(world, Vector3(0.0, 1.0, -7.1))
	var outside := _target(world, Vector3(-3.4, 1.0, -2.2))
	var too_high := _target(world, Vector3(0.0, 3.0, -2.1))
	var wall := StaticBody3D.new()
	wall.collision_layer = 2
	wall.position = Vector3(0.6,1.0,-2.0)
	_shape(wall,Vector3.ZERO,Vector3(0.52,1.4,0.4))
	world.add_child(wall)
	await physics_frame
	await physics_frame
	var origin := Vector3(0,1,0)
	var hits := Fan.contacts(world.get_world_3d().direct_space_state,origin,Vector3.FORWARD,[])
	_check(hits.size()==1 and hits[0].collider==clear,"real mask-2 cover blocks one target, clear target is deduplicated despite two shapes")
	_check(not hits.any(func(c:Dictionary): return c.collider in [beyond,outside,too_high,hidden]),"outside signed fan, beyond range, and elevated targets rejected")
	wall.queue_free()
	await physics_frame
	await physics_frame
	hits = Fan.contacts(world.get_world_3d().direct_space_state,origin,Vector3.FORWARD,[])
	_check(hits.size()==2 and hits.any(func(c:Dictionary): return c.collider == clear) and hits.any(func(c:Dictionary):return c.collider == hidden),"two actual receiver colliders contact after only cover is removed")
	_check(Item.PRISM_CAPACITY==3 and Item.PRISM_RESERVE==9 and Item.item_span(Item.PRISM_ID)==Vector2i(2,2),"independent identity, ammo defaults, and backpack span")
	print("PRISM_QUERY_SUMMARY %d PASS %d FAIL" % [passed, failures])
	quit(int(failures != 0))

func _shape(owner: CollisionObject3D, offset:Vector3, size:Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.position = offset
	shape.shape = box
	owner.add_child(shape)

func _target(parent: Node3D, at:Vector3) -> Receiver:
	var body := Receiver.new()
	body.collision_layer=8
	body.collision_mask=0
	body.position=at
	_shape(body,Vector3.ZERO,Vector3(0.5,0.57,0.5))
	parent.add_child(body)
	return body

func _check(condition:bool, label:String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	passed += int(condition)
	failures += int(not condition)
