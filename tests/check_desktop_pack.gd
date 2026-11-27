extends SceneTree
## From an empty directory: godot --headless --main-pack <absolute-pack-path> --script <absolute-check-path>.
## An empty working directory keeps unpacked source from masking missing runtime resources.
const REQUIRED: Array[String] = [
	"res://scenes/front_menu.tscn",
	"res://scenes/maps/pine_forest.tscn",
	"res://scenes/maps/depot_yard.tscn",
	"res://scenes/maps/floodway.tscn",
	"res://scenes/maps/ridge_outpost.tscn",
	"res://assets/ui/maps/depot_yard.jpg",
	"res://assets/ui/maps/floodway.jpg",
	"res://assets/audio/rifle-gun-shot-02.wav",
	"res://assets/ui/NotoSansSC.otf",
	"res://assets/ui/wenrexa/Play-Regular.ttf",
]

const EXCLUDED: Array[String] = [
	"res://assets/ui/wenrexa/reference-atlas.jpg",
	"res://assets/ui/wenrexa/field-reference/map-terrain-example.png",
	"res://assets/ui/wenrexa/field-reference/player-stats-example.png",
	"res://assets/ui/wenrexa/field-reference/player-portrait-reference.png",
	"res://assets/ui/wenrexa/field-reference/supply-red.png",
	"res://assets/ui/wenrexa/field-reference/console-white.png",
	"res://assets/ui/wenrexa/field-reference/exit-white.png",
]

func _reference_import_cache_present(resource_path: String) -> bool:
	var cache := DirAccess.open("res://.godot/imported")
	if cache == null:
		return false
	var prefix := resource_path.get_file() + "-"
	for name in cache.get_files():
		if name.begins_with(prefix):
			return true
	return false

func _initialize() -> void:
	var failures: Array[String] = []
	if not FileAccess.file_exists("res://project.binary"):
		failures.append("embedded project configuration missing")
	for resource_path in REQUIRED:
		if not ResourceLoader.exists(resource_path) or ResourceLoader.load(resource_path) == null:
			failures.append("missing runtime resource: " + resource_path)
	for resource_path in EXCLUDED:
		if (ResourceLoader.exists(resource_path)
				or FileAccess.file_exists(resource_path)
				or FileAccess.file_exists(resource_path + ".import")
				or FileAccess.file_exists(resource_path + ".remap")
				or _reference_import_cache_present(resource_path)):
			failures.append("reference art present: " + resource_path)
	for prefix in ["tests", "tools", "docs", "verification", "assets/animations/local"]:
		var directory := DirAccess.open("res://" + prefix)
		if directory != null and (not directory.get_files().is_empty() or not directory.get_directories().is_empty()):
			failures.append("dev-only tree present: " + prefix)
	print("ARC_PACK_AUDIT ", JSON.stringify({"required": REQUIRED.size(), "excluded": EXCLUDED.size(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)
