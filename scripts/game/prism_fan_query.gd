extends RefCounted
## The physics authority, not visual rays. Collect all eligible contacts before
## applying any hit, so this same shot cannot remove its own blocker first.
const RANGE := 6.0
const HALF_ANGLE := PI / 5.0
const HIT_MASK := 11
const ACTOR_LAYER := 8

static func contacts(space: PhysicsDirectSpaceState3D, origin: Vector3, view: Vector3, exclude: Array[RID]) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var seen := {}
	var sphere := SphereShape3D.new()
	sphere.radius = RANGE
	var discovery := PhysicsShapeQueryParameters3D.new()
	discovery.shape = sphere
	discovery.transform.origin = origin
	discovery.collision_mask = ACTOR_LAYER
	discovery.exclude = exclude
	for overlap in space.intersect_shape(discovery,64):
		var body := overlap.collider as CollisionObject3D
		if not is_instance_valid(body) or not body.has_method("receive_hit"):
			continue
		var id := body.get_instance_id()
		if seen.has(id):
			continue
		var owner_id := body.shape_find_owner(int(overlap.shape))
		var center := (body.global_transform * body.shape_owner_get_transform(owner_id)).origin
		var offset := center - origin
		if offset.length_squared() <= 0.0001:
			continue
		# Short horizontal fan with a bounded vertical aperture, not a sphere.
		var length := offset.length()
		var direction := offset / length
		var forward := direction.dot(view)
		var side := view.cross(Vector3.UP).normalized()
		if side.is_zero_approx(): side = Vector3.RIGHT
		var up := side.cross(view).normalized()
		if length > RANGE or forward <= 0.0 or absf(direction.dot(side)) > forward*tan(HALF_ANGLE) or absf(direction.dot(up)) > forward*0.40:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin,center,HIT_MASK,exclude)
		ray.hit_from_inside = true
		var contact := space.intersect_ray(ray)
		if not contact.is_empty() and contact.collider == body:
			seen[id] = true
			hits.append(contact)
	return hits
