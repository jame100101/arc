extends SceneTree
## Targeted actual inherited class on the unmodified three-argument API (Ridge).
const Ridge=preload("res://scripts/enemies/ridge_relay_guard.gd")
class Combat extends Node:
	func receive_attack(_damage: int, _position: Vector3, _angle: float) -> Dictionary:
		return {}
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var ok:=true
	var target:=Node3D.new()
	var combat:=Combat.new()
	root.add_child(target)
	root.add_child(combat)
	for i in 3:
		var guard=Ridge.new()
		guard.ridge_shell=i
		root.add_child(guard)
		var configured: bool=guard.setup(target,PackedVector3Array([Vector3.ZERO]),combat)==OK
		var body:Node3D=guard.get("_body_visual")
		var expected: int=9 if i==0 else (16 if i==1 else 15)
		var meshes:=body.find_children("*","MeshInstance3D",true,false)
		var same: bool=configured and guard.collision_layer==8 and not guard.get("_ground_sample").is_valid() \
			and guard.get("_shell")==null and guard.get("_visual_clips")==null \
			and body.find_child("Shell_Head",true,false)==null and meshes.size()==expected
		print("RIDGE_SHELL|",i,"|",meshes.size(),"|",same)
		ok=ok and same
		guard.free()
	quit(0 if ok else 1)
