extends StaticBody3D
## Explicit stationary training rig, not claimed as enemy AI.
const RECOIL_DURATION := 0.38
const PLATE_REST := Vector3(0, 1.15, 0)
const PLATE_COLOR := Color("7f9da6")
const CONTACT_COLOR := Color("ffdda0")
var combat: Node3D
var health := 600
var max_health := 600
var striker := false
var armed := false
var clock := 0.0
var respawn_time := 0.0
var hit_count := 0
var last_attack_id := -1
var plate: MeshInstance3D
var bar: Label3D
var arm: Node3D
var _recovering := false
var _plate_root: Node3D
var _plate_collision: CollisionShape3D
var _contact_recoil := Vector3.ZERO
var _contact_translation := Vector3.ZERO
var _recoil_elapsed := RECOIL_DURATION
func _ready() -> void:
	collision_layer=8;collision_mask=0
	add_to_group("melee_targets")
	# Match contact geometry to visible plate, head and stem.
	var cs:=CollisionShape3D.new();var shape:=BoxShape3D.new()
	shape.size=Vector3(0.66,0.73,0.34);cs.shape=shape;cs.position.y=1.15;add_child(cs);_plate_collision=cs
	var head_cs:=CollisionShape3D.new();var head_shape:=SphereShape3D.new()
	head_shape.radius=0.16;head_cs.shape=head_shape;head_cs.position.y=1.72;add_child(head_cs)
	var stem_cs:=CollisionShape3D.new();var stem_shape:=CylinderShape3D.new()
	stem_shape.radius=0.10;stem_shape.height=1.4;stem_cs.shape=stem_shape;stem_cs.position.y=0.8;add_child(stem_cs)
	var floor_mesh:=CylinderMesh.new();floor_mesh.top_radius=0.65;floor_mesh.bottom_radius=0.65;floor_mesh.height=0.10
	_add_mesh(floor_mesh,Vector3(0,0.05,0),Color("222f36"))
	var stem:=CylinderMesh.new();stem.top_radius=0.085;stem.bottom_radius=0.10;stem.height=1.4
	_add_mesh(stem,Vector3(0,0.8,0),Color("293f48"))
	var body:=BoxMesh.new();body.size=Vector3(0.66,0.73,0.30)
	_plate_root=Node3D.new();_plate_root.name="PlateContactResponse";add_child(_plate_root);_plate_root.position=Vector3(0,1.15,0)
	plate=_add_mesh(body,Vector3(0,1.15,0),Color("7f9da6"))
	plate.reparent(_plate_root)
	for x in [-0.23,0.23]:
		var strip:=BoxMesh.new();strip.size=Vector3(0.04,0.6,0.02)
		_add_mesh(strip,Vector3(x,1.15,0.165),Color("25cfe7")).reparent(_plate_root)
	var head:=SphereMesh.new();head.radius=0.16;head.height=0.32
	_add_mesh(head,Vector3(0,1.72,0),Color("a0b0ad"))
	arm=Node3D.new();arm.position=Vector3(0,1.2,0);add_child(arm)
	var spar:=MeshInstance3D.new();var spar_mesh:=BoxMesh.new();spar_mesh.size=Vector3(0.08,0.08,1.30)
	spar.mesh=spar_mesh;spar.position=Vector3(0.10,0,-0.55);arm.add_child(spar)
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("db9755");spar.material_override=mat
	arm.visible=striker
	arm.rotation.y=1.3
	bar=Label3D.new();bar.position=Vector3(0,2.2,0);bar.font_size=36;bar.pixel_size=0.008;bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	bar.outline_size=5;add_child(bar);_update_label()
func _add_mesh(mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var m:=MeshInstance3D.new();m.mesh=mesh;m.position=pos
	var mat:=StandardMaterial3D.new();mat.albedo_color=color;mat.metallic=0.6;mat.roughness=0.4
	m.material_override=mat;add_child(m);return m
func receive_hit(amount: int, attack_id: int, point: Vector3) -> bool:
	if amount<=0 or health<=0 or last_attack_id==attack_id: return false
	last_attack_id=attack_id;hit_count+=1;health=maxi(0,health-amount)
	# Contact bends the mounted plate, not the stationary training-rig body.
	# Its collider follows the same small transform so subsequent blade sweeps
	# still strike visible geometry, including during rapid repeated attacks.
	var incoming:Vector3=global_basis.inverse()*(global_position-combat.player.global_position)
	incoming.y=0.0;incoming=incoming.normalized()
	if incoming.is_zero_approx():incoming=Vector3.FORWARD
	var strength:=clampf(float(amount)/185.0,0.65,1.0)
	var contact:=to_local(point)-PLATE_REST
	contact=Vector3(clampf(contact.x,-0.33,0.33),clampf(contact.y,-0.365,0.365),clampf(contact.z,-0.17,0.17))
	var torque:=contact.cross(incoming)
	_contact_recoil=(Vector3(incoming.z*0.15,0.0,-incoming.x*0.15)+torque*0.16)*strength
	_contact_translation=incoming*0.018*strength
	_recoil_elapsed=0.0
	_apply_contact_response()
	combat.impact(point,Color("7af6ff"))
	if health<=0:respawn_time=4.0;collision_layer=0;plate.rotation.z=0.35
	_update_label();return true
func _physics_process(delta:float) -> void:
	_recoil_elapsed=minf(RECOIL_DURATION,_recoil_elapsed+maxf(delta,0.0))
	_apply_contact_response()
	if health<=0:
		respawn_time-=delta
		if respawn_time<=0: reset_target()
		return
	if not striker:return
	if not armed:
		arm.rotation.y=move_toward(arm.rotation.y,1.3,delta*8.0);_recovering=false
		return
	var player:Node3D=combat.mission.player
	if player.global_position.distance_to(global_position)>2.4:clock=0.0;_update_label();return
	clock+=delta
	if _recovering and clock<0.35:
		arm.rotation.y=lerpf(0.0,1.3,smoothstep(0.0,0.35,clock))
	elif clock<1.4:
		_recovering=false;arm.rotation.y=1.3
	elif clock<1.75:
		arm.rotation.y=lerpf(1.3,2.0,smoothstep(1.4,1.75,clock))
	else:
		arm.rotation.y=lerpf(2.0,0.0,smoothstep(1.75,2.1,clock))
	_update_label()
	if clock>=2.1:
		# Strike only where the visible club actually reaches. The cylinder body
		# of the player must be the first ray hit; walls/props stop this strike.
		arm.rotation.y=0.0
		strike_player()
		clock=0.0;_recovering=true
func _apply_contact_response() -> void:
	# An immediate dent-like kick reads on the contact frame, reaches maximum
	# deflection in 30 ms, then makes one small damped rebound before settling.
	var recoil:=0.0
	if _recoil_elapsed<0.03:
		recoil=lerpf(0.65,1.0,smoothstep(0.0,0.03,_recoil_elapsed))
	elif _recoil_elapsed<RECOIL_DURATION:
		var recovery:=_recoil_elapsed-0.03
		recoil=cos(recovery*23.0)*exp(-recovery*11.0)*(1.0-smoothstep(0.25,0.35,recovery))
	_plate_root.rotation=_contact_recoil*recoil
	_plate_root.position=PLATE_REST+_contact_translation*recoil
	_plate_collision.transform=_plate_root.transform
	# A brief contact flash, not a lingering damage tint or an added light.
	var flash:=1.0-smoothstep(0.035,0.14,_recoil_elapsed)
	plate.material_override.albedo_color=PLATE_COLOR.lerp(CONTACT_COLOR,flash)

func strike_player() -> bool:
	var from:=arm.to_global(Vector3(0.10,0,0.10))
	var tip:=arm.to_global(Vector3(0.10,0,-1.20))
	var query:=PhysicsRayQueryParameters3D.create(from,tip,7,[get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider==combat.mission.player:
		combat.receive_attack(100,global_position,42.0)
		return true
	return false

func _update_label() -> void:
	bar.text=("GUARD RIG · T ON/OFF" if striker else "STRIKE TARGET")+"\n%d / %d"%[health,max_health]
	if striker:bar.text+="\n"+("STRIKE IN %.1f"%maxf(0.0,2.1-clock) if armed else "SAFE / OFF")
	bar.modulate=Color("ffbc78") if armed and clock>1.4 else Color("e4eee8")
func reset_target() -> void:
	health=max_health;last_attack_id=-1;collision_layer=8;clock=0;_recovering=false;arm.rotation.y=1.3;plate.rotation=Vector3.ZERO
	_contact_recoil=Vector3.ZERO;_contact_translation=Vector3.ZERO;_recoil_elapsed=RECOIL_DURATION
	respawn_time=0.0;_apply_contact_response();_update_label()
