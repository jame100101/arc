extends SceneTree
## External fixture only: authored Ridge scene + survey camera, HUD hidden in memory.
const SCENE := "res://scenes/maps/ridge_outpost.tscn"
const SIZE := Vector2i(960,480)
const EYE := Vector3(4.1,7.8,14.5)
const LOOK_AT := Vector3(-1.75,3.05,0.35)
const SHOT_FOV := 61.0
var output := ""
var geometry_only := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
		if arg=="--geometry-only":geometry_only=true
	run.call_deferred()

func gate(ok: bool, note: String, detail: Dictionary = {}) -> bool:
	print("RIDGE_PREVIEW|", "PASS|" if ok else "FAIL|", note, "|",JSON.stringify(detail))
	if not ok:quit(1)
	return ok

func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func run() -> void:
	var headless := DisplayServer.get_name()=="headless"
	if not gate((headless and geometry_only and output.is_empty()) or (not headless and not geometry_only and output.is_absolute_path()),
			"explicit geometry-only or rendered output mode"):return
	root.size=SIZE
	if not gate(change_scene_to_file(SCENE)==OK,"loaded exact production Ridge scene"):return
	await wait_frames(16)
	if not gate(is_instance_valid(current_scene) and current_scene.scene_file_path==SCENE
			and bool(current_scene.get("ready_for_play")),"direct scene reached ready"):return
	var world := current_scene as Node3D
	var campaign := root.get_node("ArcCampaign")
	if not gate(not campaign.owns(world) and not bool(world.get("side_contract"))
			and campaign.snapshot().is_empty(),"preview never binds a campaign profile or enrolls a mission"):return
	var hud := world.get_node("HUD") as CanvasLayer
	hud.hide()
	var camera := Camera3D.new()
	camera.name="ThumbnailOnlyCamera"
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=SHOT_FOV
	camera.near=0.1
	camera.far=120.0
	world.add_child(camera)
	camera.position=EYE
	camera.look_at(world.to_global(LOOK_AT),Vector3.UP)
	camera.make_current()
	await wait_frames(4)
	if not gate(root.size==SIZE and root.get_camera_3d()==camera and not hud.visible,
			"960 by 480 active fixture camera with only HUD hidden"):return
	var aim_targets := {
		"relay":(world.get_node("RelayBeacon") as Node3D).to_global(Vector3(0,1.3,0.4)),
		"mast":(world.get_node("Mast") as Node3D).to_global(Vector3(0,8.6,0)),
		"shed":(world.get_node("ServiceShed") as Node3D).to_global(Vector3(0,1.45,0.4))}
	for id in aim_targets:
		var point: Vector3=aim_targets[id]
		var uv := camera.unproject_position(point)
		if not gate(not camera.is_position_behind(point) and Rect2(Vector2(18,14),Vector2(924,452)).has_point(uv),
				"authored "+str(id)+" framed with margin",{"pixel":str(uv)}):return
	var player := world.get_node("Player") as Node3D
	var head := player.global_position+Vector3.UP*1.9
	var foot := player.global_position
	var bound := Rect2(Vector2(-18,-18),Vector2(996,516))
	if not gate((camera.is_position_behind(head) or not bound.has_point(camera.unproject_position(head)))
			and (camera.is_position_behind(foot) or not bound.has_point(camera.unproject_position(foot))),
			"player naturally outside thumbnail without hiding model",{"head_pixel":str(camera.unproject_position(head))}):return
	if geometry_only:
		print("RIDGE_PREVIEW_GEOMETRY_ONLY|PASS|no pixels")
		quit()
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not gate(not image.is_empty() and image.get_size()==SIZE,"read back actual rendered 960 by 480 pixels"):return
	var small:=image.duplicate() as Image
	small.resize(24,12,Image.INTERPOLATE_LANCZOS)
	var lo:=1.0
	var hi:=0.0
	for y in small.get_height():
		for x in small.get_width():
			var value:=small.get_pixel(x,y).get_luminance()
			lo=minf(lo,value)
			hi=maxf(hi,value)
	if not gate(hi-lo>=0.20,"render has scene luminance range",{"min":lo,"max":hi}):return
	if not gate(image.save_png(output)==OK,"saved single Ridge PNG for human review"):return
	print("RIDGE_PREVIEW_READY_FOR_REVIEW|",output)
	quit()
