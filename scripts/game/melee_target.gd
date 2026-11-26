extends StaticBody3D
## Stationary, skeletal training partner. Shares the player's exact UBC scene.
## Reactions only change presentation; the target never navigates or moves.
const CHAR_SCENE := preload("res://assets/characters/ubc_male/ubc_male.scn")
const IDLE_LIBRARY := preload("res://assets/animations/ual_clips.res")
const RECOIL_DURATION := 0.62
const RifleImpact = preload("res://scripts/game/rifle_target_impact.gd")
const MAX_RIFLE_IMPACTS := 8
var rifle_impacts: Array[Node3D] = []
var _rifle_hit := false
const Ragdoll = preload("res://scripts/game/humanoid_ragdoll.gd")
var combat: Node3D
var health := 600
var max_health := 600
var striker := false
var armed := false
var clock := 0.0
var respawn_time := 0.0
var hit_count := 0
var last_attack_id := -1
var bar: Label3D
var arm: Node3D
var character: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var _recovering := false
var _recoil_elapsed := RECOIL_DURATION
var _contact_recoil := Vector3.ZERO
var _hit_region := "body"
var _bone_shapes: Array[Dictionary] = []
var _bones := {}
var ragdoll: Node3D
var last_hit_bone := ""
var severed_region := ""

func _ready() -> void:
	collision_layer=8;collision_mask=0
	add_to_group("melee_targets")
	character=CHAR_SCENE.instantiate();character.name="UBCMale";add_child(character)
	# Like the controlled player, the imported model faces local -Z.
	character.rotation.y=PI
	skeleton=character.find_child("Skeleton3D",true,false)
	for index in skeleton.get_bone_count():_bones[skeleton.get_bone_name(index)]=index
	anim_player=AnimationPlayer.new();anim_player.name="TargetAnimation";add_child(anim_player)
	anim_player.root_node=anim_player.get_path_to(character)
	anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib:=AnimationLibrary.new();lib.add_animation("idle",IDLE_LIBRARY.get_animation("idle"))
	anim_player.add_animation_library("",lib);anim_player.play("idle");anim_player.advance(0.0)
	# Capsules follow the actual skinned skeleton, including during reactions.
	_add_bone_shape("pelvis","spine_03",0.20)
	_add_bone_shape("neck_01","Head",0.145,0.13)
	for side in ["l","r"]:
		_add_bone_shape("upperarm_"+side,"lowerarm_"+side,0.085)
		_add_bone_shape("lowerarm_"+side,"hand_"+side,0.07)
		_add_bone_shape("thigh_"+side,"calf_"+side,0.115)
		_add_bone_shape("calf_"+side,"foot_"+side,0.085)
	arm=Node3D.new();arm.position=Vector3(0,1.2,0);add_child(arm)
	var spar:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(0.08,0.08,1.30)
	spar.mesh=mesh;spar.position=Vector3(0.10,0,-0.55);arm.add_child(spar)
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("db9755");spar.material_override=mat
	arm.visible=striker and armed;arm.rotation.y=1.3
	bar=Label3D.new();bar.position=Vector3(0,2.25,0);bar.font_size=32;bar.pixel_size=0.005
	bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED;bar.outline_size=1;add_child(bar)
	_apply_contact_response();_update_label()
	ragdoll=Ragdoll.new();ragdoll.name="HumanoidPhysics";add_child(ragdoll);ragdoll.setup(skeleton)

func _add_bone_shape(from_bone:String,to_bone:String,radius:float,extra:=0.0) -> void:
	assert(_bones.has(from_bone) and _bones.has(to_bone),"UBC training target bone missing")
	var cs:=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=radius
	cs.shape=shape;cs.name="Hit_"+from_bone;add_child(cs)
	_bone_shapes.append({"node":cs,"from":_bones[from_bone],"to":_bones[to_bone],"extra":extra})

func receive_melee_hit(amount:int,attack_id:int,point:Vector3,context:Dictionary) -> bool:
	return receive_hit(amount,attack_id,point,context)

func _contact_bone(shape_index:int,point:Vector3) -> String:
	if shape_index>=0:
		var owner_id:=shape_find_owner(shape_index)
		var shape_node:=shape_owner_get_owner(owner_id)
		for entry in _bone_shapes:
			if entry.node==shape_node:return skeleton.get_bone_name(entry.from)
	# Compatibility callers without a physics shape get the nearest real
	# skeleton segment, never a fixed preferred arm.
	var nearest:="pelvis";var distance:=INF
	for entry in _bone_shapes:
		var a:=skeleton.global_transform*skeleton.get_bone_global_pose(entry.from).origin
		var b:=skeleton.global_transform*skeleton.get_bone_global_pose(entry.to).origin
		var d:=point.distance_squared_to(Geometry3D.get_closest_point_to_segment(point,a,b))
		if d<distance:distance=d;nearest=skeleton.get_bone_name(entry.from)
	return nearest

func receive_hit(amount:int,attack_id:int,point:Vector3,context:Dictionary={}) -> bool:
	if amount<=0 or health<=0 or last_attack_id==attack_id:return false
	last_attack_id=attack_id;hit_count+=1;health=maxi(0,health-amount)
	var incoming:=Vector3.FORWARD
	if is_instance_valid(combat) and is_instance_valid(combat.player):
		incoming=global_basis.inverse()*(global_position-combat.player.global_position)
	_rifle_hit=context.get("weapon","")=="rifle"
	if _rifle_hit and context.get("direction",Vector3.ZERO) is Vector3:
		var shot_direction:Vector3=context.get("direction",Vector3.ZERO)
		if not shot_direction.is_zero_approx():incoming=global_basis.inverse()*shot_direction
	incoming.y=0.0;incoming=incoming.normalized()
	if incoming.is_zero_approx():incoming=Vector3.FORWARD
	last_hit_bone=_contact_bone(int(context.get("shape_index",-1)),point)
	var contact:=to_local(point)
	_hit_region="head" if contact.y>1.5 else ("leg" if contact.y<0.8 else "body")
	var strength:=clampf(float(amount)/185.0,0.55,1.0)
	_contact_recoil=Vector3(incoming.z*0.30,clampf(contact.x,-0.4,0.4)*incoming.z*0.45,-incoming.x*0.26)*strength
	_recoil_elapsed=0.0
	if _rifle_hit:
		_spawn_rifle_impact(point,context.get("direction",global_basis*incoming))
	if health<=0:respawn_time=4.0;collision_layer=0
	# Re-evaluate idle before applying a new hit: repeated hits cannot stack
	# rotations, and a duplicate attack cannot restart the response.
	_pose_frame(0.0)
	if health<=0:
		# Temporary training marks use single-bone anchors, not deformed-skin
		# barycentric attachments. Retire them on death rather than floating
		# above the multi-weight ragdoll mesh.
		_clear_rifle_impacts()
		arm.visible=false
		severed_region=last_hit_bone if context.get("weapon","") in ["sword","axe"] and last_hit_bone in ["upperarm_l","lowerarm_l","upperarm_r","lowerarm_r","thigh_l","calf_l","thigh_r","calf_r"] else ""
		var direction:Vector3=context.get("direction",global_basis*incoming)
		if direction.is_zero_approx():direction=global_basis*incoming
		ragdoll.start(severed_region,point,direction.normalized()*clampf(float(amount)*0.045,4.0,12.0))
	if is_instance_valid(combat) and not _rifle_hit:combat.impact(point,Color("7af6ff"))
	_update_label();return true

func _physics_process(delta:float) -> void:
	delta=maxf(delta,0.0)
	_recoil_elapsed=minf(RECOIL_DURATION,_recoil_elapsed+delta)
	if health>0:_pose_frame(delta)
	if health<=0:
		respawn_time-=delta
		if respawn_time<=0:reset_target()
		else:_update_label()
		return
	arm.visible=striker and armed
	if not striker:return
	if not armed:
		arm.rotation.y=move_toward(arm.rotation.y,1.3,delta*8.0);_recovering=false
		return
	var player:Node3D=combat.mission.player
	if player.global_position.distance_to(global_position)>2.4:clock=0.0;_update_label();return
	clock+=delta
	if _recovering and clock<0.35:arm.rotation.y=lerpf(0.0,1.3,smoothstep(0.0,0.35,clock))
	elif clock<1.4:_recovering=false;arm.rotation.y=1.3
	elif clock<1.75:arm.rotation.y=lerpf(1.3,2.0,smoothstep(1.4,1.75,clock))
	else:arm.rotation.y=lerpf(2.0,0.0,smoothstep(1.75,2.1,clock))
	_update_label()
	if clock>=2.1:
		arm.rotation.y=0.0;strike_player();clock=0.0;_recovering=true

func _pose_frame(delta:float) -> void:
	skeleton.reset_bone_poses()
	anim_player.advance(delta)
	_apply_contact_response()

func _rotate_bone(bone:String,angles:Vector3) -> void:
	var index:int=_bones[bone]
	skeleton.set_bone_pose_rotation(index,skeleton.get_bone_pose_rotation(index)*Quaternion.from_euler(angles))

func _apply_contact_response() -> void:
	# Immediate flinch, 65 ms compression, then a damped recovery. Rotating
	# individual spine/head/arm joints reads as flesh, never a rigid plate tilt.
	var weight:=0.0
	if _recoil_elapsed<0.065:weight=lerpf(0.6,1.0,smoothstep(0.0,0.065,_recoil_elapsed))
	elif _recoil_elapsed<RECOIL_DURATION:
		var t:=(_recoil_elapsed-0.065)/(RECOIL_DURATION-0.065)
		weight=cos(t*4.5)*pow(1.0-t,2.0)
	var bend:=_contact_recoil*weight
	# Bones are in model space, which faces opposite to the collision root.
	bend.x=-bend.x;bend.z=-bend.z
	if health<=0:bend+=Vector3(-0.30,0.0,0.05)*smoothstep(0.0,0.25,4.0-respawn_time)
	_rotate_bone("spine_01",bend*0.32)
	_rotate_bone("spine_02",bend*0.43)
	_rotate_bone("spine_03",bend*0.55)
	_rotate_bone("neck_01",bend*(-0.25 if _hit_region!="head" else 0.55))
	_rotate_bone("Head",bend*(0.30 if _hit_region!="head" else 1.10))
	for side in ["l","r"]:
		var sign_side:=1.0 if side=="l" else -1.0
		_rotate_bone("upperarm_"+side,Vector3(-absf(weight)*0.20,0,sign_side*absf(weight)*0.12))
		_rotate_bone("lowerarm_"+side,Vector3(0,0,sign_side*absf(weight)*0.24))
	if _rifle_hit and not last_hit_bone.is_empty():
		# Add recoil only at the contacted limb. Torso/head retain the layered
		# spine response; rifle hits never opt into melee dismemberment.
		if last_hit_bone.begins_with("upperarm") or last_hit_bone.begins_with("lowerarm"):
			_rotate_bone(last_hit_bone,bend*1.4+Vector3(-absf(weight)*0.24,0,0))
		elif last_hit_bone.begins_with("thigh") or last_hit_bone.begins_with("calf"):
			_rotate_bone(last_hit_bone,bend*0.60+Vector3(absf(weight)*0.18,0,0))
	_sync_hit_shapes()

func _sync_hit_shapes() -> void:
	skeleton.force_update_all_bone_transforms()
	var skel_to_body:=global_transform.affine_inverse()*skeleton.global_transform
	for entry in _bone_shapes:
		var a:Vector3=skel_to_body*skeleton.get_bone_global_pose(entry.from).origin
		var b:Vector3=skel_to_body*skeleton.get_bone_global_pose(entry.to).origin
		var direction:Vector3=(b-a).normalized()
		var cs:CollisionShape3D=entry.node
		cs.shape.height=maxf(cs.shape.radius*2.0,a.distance_to(b)+cs.shape.radius*2.0+entry.extra)
		cs.transform=Transform3D(Basis(Quaternion(Vector3.UP,direction)),(a+b)*0.5+direction*entry.extra*0.5)

func strike_player() -> bool:
	if health<=0:return false
	var from:=arm.to_global(Vector3(0.10,0,0.10))
	var tip:=arm.to_global(Vector3(0.10,0,-1.20))
	var query:=PhysicsRayQueryParameters3D.create(from,tip,7,[get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider==combat.mission.player:
		combat.receive_attack(100,global_position,42.0,true)
		return true
	return false

func _update_label() -> void:
	bar.text="%d / %d"%[health,max_health]
	if health<=0:bar.text="恢复中"
	elif striker:bar.text+="\n"+("对练中" if armed else "T · 开始对练")
	bar.modulate=Color("ffbc78") if armed and clock>1.4 else Color("e4eee8")

func _spawn_rifle_impact(point:Vector3,direction:Vector3) -> void:
	for i in range(rifle_impacts.size()-1,-1,-1):
		if not is_instance_valid(rifle_impacts[i]) or rifle_impacts[i].is_queued_for_deletion():rifle_impacts.remove_at(i)
	while rifle_impacts.size()>=MAX_RIFLE_IMPACTS:
		var oldest:Node3D=rifle_impacts.pop_front()
		remove_child(oldest);oldest.queue_free()
	var effect:=RifleImpact.new();effect.name="RifleContactBurst";add_child(effect)
	effect.setup(skeleton,int(_bones[last_hit_bone]),point,direction)
	rifle_impacts.append(effect)

func _clear_rifle_impacts() -> void:
	for effect in rifle_impacts:
		if is_instance_valid(effect):
			effect.visible=false
			remove_child(effect);effect.queue_free()
	rifle_impacts.clear()

func reset_target() -> void:
	_clear_rifle_impacts();_rifle_hit=false
	if is_instance_valid(ragdoll):ragdoll.reset_ragdoll()
	severed_region="";last_hit_bone=""
	health=max_health;last_attack_id=-1;collision_layer=8;clock=0;_recovering=false;arm.rotation.y=1.3
	_contact_recoil=Vector3.ZERO;_recoil_elapsed=RECOIL_DURATION;respawn_time=0.0;_hit_region="body"
	_pose_frame(0.0);_update_label()
