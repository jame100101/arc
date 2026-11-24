extends Node
## One physics callback after the character has resolved collision for this tick.
## The owning map still controls pause, dwell, objectives and settlement.
var evaluate: Callable

func _physics_process(delta: float) -> void:
	evaluate.call(delta)
