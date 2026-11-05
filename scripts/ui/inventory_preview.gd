extends Control
## F6 entry point for the inventory itself. The demo's F5 entry remains untouched.
func _ready() -> void:
	var inventory := preload("res://scripts/ui/wenrexa_inventory.gd").new()
	add_child(inventory)
	inventory.close_requested.connect(_return_to_field)
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_TAB]:
		_return_to_field()
func _return_to_field() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/field_run.tscn")
