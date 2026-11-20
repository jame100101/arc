extends "res://scripts/enemies/pine_recon_guard.gd"
## Reuse the established game actor and damage interfaces in a new map.
## This is not a new behavior class for the three-enemy target.
const RIDGE_RADIUS := 12.0

func _inside(point: Vector3) -> bool:
	return Vector2(point.x, point.z).length_squared() <= RIDGE_RADIUS * RIDGE_RADIUS
