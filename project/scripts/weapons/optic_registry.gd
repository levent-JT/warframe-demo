extends RefCounted

# Shared by loadouts, the physical glass and the scope HUD. A preset contains
# only drawing data. Neither optics nor their textures are executable resources.
const Files = preload("res://scripts/core/cosmetic_files.gd")
const Marks = preload("res://scripts/ui/scopes/optic_marks.gd")
const Model = preload("res://scripts/weapons/geometry/optic_model.gd")
const DEFAULT := "panoramic"
const AUTO := "auto"
const SHAPES := ["dot", "ring", "bracket", "chevron", "cross", "diamond", "texture"]
const ALLOWED := ["id", "kind", "name", "author", "description", "sort_order", "shape",
	"color", "size", "thickness", "texture", "frame", "frame_color", "frame_glb"]
const LIMIT := 32
const RED := Color(0.98, 0.16, 0.26)
const BUILTIN := [
	["1x", DEFAULT, "全景红点", "dot", RED],
	["1x", "holo2", "全息二型", "ring", RED],
	["1x", "osight", "Osight 微型", "bracket", Color(0.18, 0.98, 0.44)],
	["1x", "cobra", "Cobra 准直", "chevron", RED],
	["scope", AUTO, "跟随武器皮肤", "cross", Color.WHITE],
	["scope", "classic", "经典十字", "cross", Color.ORANGE_RED],
	["scope", "phantom", "幻影全息", "cross", Color("24e0ff")],
	["scope", "orokin", "金饰瞄具", "cross", Color("fad13c")],
]

static var _items := {}
static var _by_id := {}
static var _errors: Array[String] = []
static var _checked := 0

static func _insert(item: Dictionary) -> void:
	_by_id[item.id] = item
	_items[item.kind].append(item)

static func reload() -> void:
	_items = {"1x": [], "scope": []}
	_by_id = {}
	_errors.clear()
	_checked = 0
	for row in BUILTIN:
		_insert({"kind": row[0], "id": row[1], "name": row[2], "shape": row[3],
			"color": row[4], "size": 1.0, "thickness": 1.0, "texture": null,
			"frame": "none", "frame_color": Color("58758a"), "builtin": true})
	var custom: Array[Dictionary] = []
	for root in Files.roots("optics"):
		for folder in Files.subdirs(root):
			var path := root.path_join(folder).path_join("optic.json")
			_checked += 1
			var raw := Files.read_manifest(path)
			var problem := _problem(raw, folder)
			if not problem.is_empty():
				_errors.append(path + ": " + problem)
				continue
			var model: ArrayMesh
			if raw.has("frame_glb"):
				if not Files.internal(path):
					_errors.append(path + ": only reviewed built-in optics may load frame_glb")
					continue
				model = Model.read(path.get_base_dir(), raw.frame_glb, raw.kind == "scope")
				if not model:
					_errors.append(path + ": invalid GLB frame, check static mesh, size and lens clearance")
					continue
			var tex: Texture2D
			if raw.shape == "texture":
				tex = Files.texture(Files.asset(path.get_base_dir(), raw.texture))
				if not tex or tex.get_width() != tex.get_height() or tex.get_width() > 512:
					_errors.append(path + ": expected a square reticle texture up to 512 px")
					continue
			var entry := {
				"kind": raw.kind, "id": folder, "name": raw.name.strip_edges(),
				"author": raw.get("author",""), "description": raw.get("description",""),
				"shape": raw.shape, "color": Color.html(raw.color),
				"size": float(raw.get("size", 1.0)), "thickness": float(raw.get("thickness", 1.0)),
				"texture": tex, "frame": raw.get("frame", "none"),
				"model": model,
				"frame_color": Color.html(raw.get("frame_color", "#58758a")),
				"sort_order": int(raw.get("sort_order", 100)), "builtin": false,
			}
			# Reserve IDs before sorting so a lower sort_order cannot shadow a
			# bundled optic. Keep a fixed upper bound on the texture cache.
			_by_id[folder] = entry
			custom.append(entry)
	custom.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.sort_order < b.sort_order if a.sort_order != b.sort_order else a.id < b.id)
	for item in custom:
		_items[item.kind].append(item)

static func _problem(raw: Dictionary, folder: String) -> String:
	if raw.is_empty(): return "missing or invalid manifest"
	if not Files.valid_id(raw.get("id")) or raw.id != folder: return "invalid id or folder mismatch"
	if _by_id.has(folder): return "reserved or duplicate id"
	if not raw.get("kind") in ["1x", "scope"]: return "expected kind 1x or scope"
	if not Files.title(raw.get("name")): return "invalid name"
	if raw.has("author") and not Files.title(raw.author): return "invalid author"
	if raw.has("description") and (not raw.description is String or raw.description.length() > 256):
		return "invalid description"
	if _by_id.size() >= BUILTIN.size() + LIMIT: return "too many optics"
	for key in raw:
		if not key in ALLOWED: return "unsupported field " + str(key)
	if not raw.get("shape") in SHAPES: return "unknown shape"
	for field in ["color", "frame_color"]:
		if field == "frame_color" and not raw.has(field): continue
		if not Files.color(raw.get(field)) or raw[field].length() != 7: return "expected #RRGGBB for " + field
	if not raw.get("frame", "none") in ["none", "single", "twin", "model"]: return "invalid frame"
	if raw.get("frame","none") == "model":
		if not raw.get("frame_glb") is String or raw.frame_glb.is_empty(): return "missing frame_glb"
	elif raw.has("frame_glb"):
		return "frame_glb requires frame model"
	if raw.has("frame_color") and raw.get("frame", "none") == "none": return "frame_color requires a frame"
	if not Files.number(raw.get("size", 1.0), 0.65, 1.5): return "size outside 0.65–1.5"
	if not Files.number(raw.get("thickness", 1.0), 0.7, 1.6): return "thickness outside 0.7–1.6"
	if not Files.number(raw.get("sort_order", 100), 0, 9999): return "invalid sort_order"
	if raw.shape == "texture":
		if not raw.get("texture") is String or raw.texture.is_empty(): return "missing texture"
	elif raw.has("texture"):
		return "texture requires shape texture"
	return ""

static func validate_all() -> Dictionary:
	reload()
	return {"ok": _errors.is_empty(), "checked": _checked, "errors": _errors.duplicate()}

static func list_for(kind: String) -> Array:
	if _items.is_empty(): reload()
	return _items.get(kind, [])

static func has_id(kind: String, id: Variant) -> bool:
	if _items.is_empty(): reload()
	return id is String and _by_id.has(id) and _by_id[id].kind == kind

static func validate(kind: String, id: Variant) -> String:
	if has_id(kind, id): return id
	return AUTO if kind == "scope" else DEFAULT

static func get_optic(kind: String, id: String) -> Dictionary:
	var key := validate(kind, id)
	return _by_id[key]

static func draw_preview(canvas: Control, center: Vector2, radius: float, kind: String, id: String) -> void:
	var item := get_optic(kind, id)
	canvas.draw_circle(center, radius, Color("0d1723"), true, -1.0, true)
	canvas.draw_arc(center, radius, 0, TAU, 64, item.frame_color, 1.8, true)
	if item.frame == "twin":
		canvas.draw_arc(center, radius-3.0, 0, TAU, 64, item.frame_color, 0.8, true)
	Marks.draw(canvas, center, radius * 0.53, item)
