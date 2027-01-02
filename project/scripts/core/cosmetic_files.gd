extends RefCounted

# Mounted project resources are part of the reviewed game. External folders
# are data only. Never feed their contents to load(), even with a .remap.
const MANIFEST_LIMIT := 65536
const IMAGE_LIMIT := 8 * 1024 * 1024
const IMAGE_TYPES := ["png", "jpg", "jpeg", "webp"]

static func internal(path: String) -> bool:
	return path.begins_with("res://")

static func roots(category: String) -> Array[String]:
	var paths: Array[String] = ["res://skins/" + category]
	var bases: Array[String] = ["user://"]
	if not OS.has_feature("editor"):
		bases.append(OS.get_executable_path().get_base_dir())
	for base in bases:
		var dir := DirAccess.open(base)
		if not dir or not dir.dir_exists("skins") or dir.is_link("skins"): continue
		if dir.change_dir("skins") != OK or not dir.dir_exists(category) or dir.is_link(category): continue
		paths.append(base.path_join("skins").path_join(category))
	return paths

static func valid_id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 48 or value.begins_with("_"): return false
	for i in value.length():
		var c: int = value.unicode_at(i)
		if (c < 97 or c > 122) and (c < 48 or c > 57) and c != 95: return false
	return true

static func title(value: Variant) -> bool:
	if not value is String or value.length() > 32 or value.strip_edges().is_empty(): return false
	for i in value.length():
		if value.unicode_at(i) < 32: return false
	return true

static func number(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= low and value <= high

static func color(value: Variant) -> bool:
	return value is String and value.begins_with("#") and value.length() in [7,9] and Color.html_is_valid(value)

static func subdirs(path: String) -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(path): return result
	var dir := DirAccess.open(path)
	if not dir: return result
	for key in dir.get_directories():
		if key.begins_with(".") or key.begins_with("_"): continue
		if not internal(path) and dir.is_link(key): continue
		result.append(key)
	result.sort()
	return result

static func read_manifest(path: String) -> Dictionary:
	if not internal(path):
		var parent := DirAccess.open(path.get_base_dir())
		if not parent or parent.is_link(path.get_file()): return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MANIFEST_LIMIT: return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary: return {}
	return json.data

static func asset(base: String, relative: String) -> String:
	if relative.is_empty() or relative.length() > 192 or relative.contains(":") or relative.contains("\\"):
		return ""
	var path := base
	for segment in relative.split("/"):
		if segment.begins_with(".") or segment.ends_with(".") or not segment.is_valid_filename(): return ""
		if not internal(base):
			var parent := DirAccess.open(path)
			if not parent or parent.is_link(segment): return ""
		path = path.path_join(segment)
	return path

static func texture(path: String) -> Texture2D:
	if not path.get_extension().to_lower() in IMAGE_TYPES: return null
	if internal(path):
		return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > IMAGE_LIMIT: return null
	var image := Image.new()
	if image.load(path) != OK or image.is_empty() or maxi(image.get_width(), image.get_height()) > 2048:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
