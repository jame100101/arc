extends RefCounted
## Only the existing camera preferences. Never touches gameplay/save files.
const PATH := "user://arc_camera_preferences.cfg"
const SECTION := "camera"
const DISTANCE_MIN := 1.8
const DISTANCE_MAX := 4.2

static func read_values(path:String=PATH) -> Dictionary:
	var config:=ConfigFile.new()
	if config.load(path)!=OK:return {}
	var result:Dictionary={}
	var sensitivity=config.get_value(SECTION,"mouse_sensitivity") if config.has_section_key(SECTION,"mouse_sensitivity") else null
	if (sensitivity is float or sensitivity is int) and is_finite(float(sensitivity)):
		result.mouse_sensitivity=clampf(float(sensitivity),0.0005,0.005)
	var invert=config.get_value(SECTION,"invert_y") if config.has_section_key(SECTION,"invert_y") else null
	if invert is bool:result.invert_y=invert
	var distance=config.get_value(SECTION,"camera_distance") if config.has_section_key(SECTION,"camera_distance") else null
	if (distance is float or distance is int) and is_finite(float(distance)):
		result.camera_distance=clampf(float(distance),DISTANCE_MIN,DISTANCE_MAX)
	return result

static func write_values(sensitivity:float,invert:bool,path:String=PATH,distance:Variant=null) -> Error:
	if not is_finite(sensitivity):return ERR_INVALID_PARAMETER
	if distance != null and (not (distance is float or distance is int) or not is_finite(float(distance))):
		return ERR_INVALID_PARAMETER
	var config:=ConfigFile.new()
	var error:=config.load(path)
	# Preserve malformed/unreadable files rather than replacing unknown data.
	if error!=OK and error!=ERR_FILE_NOT_FOUND:return error
	config.set_value(SECTION,"mouse_sensitivity",clampf(sensitivity,0.0005,0.005))
	config.set_value(SECTION,"invert_y",invert)
	if distance != null:
		config.set_value(SECTION,"camera_distance",clampf(float(distance),DISTANCE_MIN,DISTANCE_MAX))
	# Reserve a unique temporary name, never overwrite another writer's temp file.
	var temporary:=path+".tmp-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if FileAccess.file_exists(temporary):return ERR_ALREADY_EXISTS
	error=config.save(temporary)
	if error!=OK:return error
	error=DirAccess.rename_absolute(temporary,path)
	if error!=OK:DirAccess.remove_absolute(temporary)
	elif OS.has_feature("web") and OS.is_userfs_persistent():
		JavaScriptBridge.force_fs_sync()
	return error
