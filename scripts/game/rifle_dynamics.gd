extends RefCounted
## Fictional gameplay tuning, not a ballistic or human biomechanics model.
## Aim precision is independent of the visual raise used for hip-fire.
const HIP_DEGREES := 2.0
const AIM_DEGREES := 0.22
const MAX_BLOOM := 2.4
var focus := 0.0
var bloom := 0.0
var turn_load := 0.0
var gun := Vector2.ZERO
var chest := Vector2.ZERO
var hips := Vector2.ZERO

func clear() -> void:
	focus=0.0; bloom=0.0; turn_load=0.0
	gun=Vector2.ZERO; chest=Vector2.ZERO; hips=Vector2.ZERO

func advance(dt:float, aiming:bool, angular_speed:float) -> void:
	if dt<=0.0:return
	focus=move_toward(focus,1.0 if aiming else 0.0,dt/(0.24 if aiming else 0.18))
	bloom=move_toward(bloom,0.0,dt*lerpf(2.0,0.7,smoothstep(0.0,1.0,focus)))
	turn_load=lerpf(turn_load,clampf(angular_speed/3.0,0.0,1.0),1.0-exp(-12.0*dt))
	# Exact critically damped solution: no Euler instability at 30/60/120 Hz,
	# no phase reset when another round is fired during recovery.
	gun=spring(gun,38.0,dt)
	chest=spring(chest,23.0,dt)
	hips=spring(hips,15.0,dt)

func fire() -> void:
	var supported:=smoothstep(0.0,1.0,focus)
	bloom=minf(MAX_BLOOM,bloom+lerpf(0.46,0.18,supported))
	# Only velocities change at a shot. Position and both hand contacts stay
	# continuous; a burst adds impulses instead of snapping the torso to zero.
	gun.y=minf(100.0,gun.y+lerpf(82.0,52.0,supported))
	chest.y=minf(75.0,chest.y+lerpf(43.0,31.0,supported))
	hips.y=minf(42.0,hips.y+lerpf(20.0,15.0,supported))

func spread_degrees(speed:float,crouched:bool) -> float:
	var aim:=smoothstep(0.0,1.0,focus)
	var move:=clampf(speed/3.6,0.0,1.0)
	var base:=lerpf(HIP_DEGREES,AIM_DEGREES,aim)
	var movement:=lerpf(1.6,0.55,aim)*move
	var turning:=lerpf(0.7,0.25,aim)*turn_load
	return (base+movement+turning+bloom)*(0.78 if crouched else 1.0)

static func spring(state:Vector2,frequency:float,dt:float) -> Vector2:
	var c:=state.y+frequency*state.x
	var attenuation:=exp(-frequency*dt)
	var result:=Vector2(state.x+c*dt,state.y-frequency*c*dt)*attenuation
	return Vector2.ZERO if result.length_squared()<0.00000001 else result

static func sample_cone(direction:Vector3,half_angle:float,rng:RandomNumberGenerator) -> Vector3:
	# Uniform solid angle, not a square yaw/pitch distribution or a ring.
	var axis:=direction.normalized()
	var tangent:=axis.cross(Vector3.UP if absf(axis.y)<0.99 else Vector3.RIGHT).normalized()
	var bitangent:=axis.cross(tangent).normalized()
	var cosine:=lerpf(1.0,cos(half_angle),rng.randf())
	var sine:=sqrt(maxf(0.0,1.0-cosine*cosine))
	var angle:=rng.randf()*TAU
	return (axis*cosine+(tangent*cos(angle)+bitangent*sin(angle))*sine).normalized()
