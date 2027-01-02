extends RefCounted

# Open Drop-In Weapon Skin Auto-Discovery Registry.
# Reviewed project content has priority over external, data-only skins.
const Files = preload("res://scripts/core/cosmetic_files.gd")
const Manifest = preload("res://scripts/weapons/weapon_skin_manifest.gd")
const MeleeDefs = preload("res://scripts/weapons/definitions/melee_weapons.gd")

const FIREARM_IDS: Array[String] = [
	"awp", "barrett", "m4", "ak", "wsp", "knell",
	"latron", "bow", "smart_pistol", "deagle", "furis", "glock", "725", "sk12", "flux",
]
const GRIP_CAPABILITIES = Manifest.GRIP_CAPABILITIES
static var _errors: Array[String] = []
static var _checked := 0
static var _loaded := false
static var _catalog: Dictionary = {} # weapon_id -> Array[Dictionary]
static var _by_id := {} # weapon_id -> {skin_id: descriptor}

static func is_valid_weapon(weapon_id: String) -> bool:
	return weapon_id in FIREARM_IDS or MeleeDefs.is_melee_weapon(weapon_id)

static func all_weapon_ids() -> Array[String]:
	var out: Array[String] = FIREARM_IDS.duplicate()
	for mid: String in MeleeDefs.MELEE_ORDER:
		out.append(mid)
	return out

static func default_skin_id(weapon_id: String) -> String:
	return "classic" if weapon_id == "awp" else "default"

static func make_default_descriptor(weapon_id: String) -> Dictionary:
	var sid := default_skin_id(weapon_id)
	return {
		"id": sid,
		"weapon": weapon_id,
		"name": "原厂经典" if weapon_id == "awp" else "原厂涂装",
		"author": "WARGAME",
		"description": "",
		"sort_order": -1000,
		"title_override": "",
		"is_default": true,
		"base_dir": "",
		"shader": "",
		"shader_params": {},
		"mesh_script": "",
		"glb": "",
		"glb_scale": 1.0,
		"glb_offset": Vector3.ZERO,
		"glb_rot_deg": Vector3.ZERO,
		"use_glb_materials": true,
		"mount_optic": false,
		"scope_style": "",
		"fx": {},
	}

static func ensure_loaded() -> void:
	if _loaded:
		return
	reload()

static func reload() -> void:
	_catalog.clear()
	_by_id.clear()
	_errors.clear()
	_checked = 0
	for wid: String in all_weapon_ids():
		var original := make_default_descriptor(wid)
		_catalog[wid] = [original]
		_by_id[wid] = {original.id: original}
	for base in Files.roots("weapons"):
		for wid in Files.subdirs(base):
			var root := base.path_join(wid)
			if not is_valid_weapon(wid):
				_errors.append(root + ": unknown weapon")
				continue
			for sid in Files.subdirs(root):
				var dir := root.path_join(sid)
				var raw := Files.read_manifest(dir.path_join("skin.json"))
				_checked += 1
				var error := "duplicate or shadowed skin" if _by_id[wid].has(sid) else Manifest.prepare(raw, dir, wid, sid)
				if error != "":
					_errors.append(dir + ": " + error)
					continue
				var desc := make_default_descriptor(wid)
				desc.merge(raw, true)
				desc.is_default = false
				desc.base_dir = dir
				desc.sort_order = int(raw.get("sort_order", 100))
				desc.mesh_available = desc.mesh_script != ""
				desc.glb_available = desc.glb != ""
				_catalog[wid].append(desc)
				_by_id[wid][sid] = desc
	for wid in _catalog:
		_catalog[wid].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.sort_order < b.sort_order if a.sort_order != b.sort_order else a.id < b.id)
	_loaded = true

static func get_skins_for_weapon(weapon_id: String) -> Array:
	ensure_loaded()
	if _catalog.has(weapon_id):
		return _catalog[weapon_id]
	return [make_default_descriptor(weapon_id)]

static func get_descriptor(weapon_id: String, skin_id: String) -> Dictionary:
	var list := get_skins_for_weapon(weapon_id)
	return _by_id[weapon_id].get(skin_id, list[0]) if _by_id.has(weapon_id) else list[0]

static func has_custom_visual(desc: Dictionary) -> bool:
	return not desc.get("is_default", true)

static func resolve_fx_color(desc: Dictionary, key: String, fallback: Color) -> Color:
	return desc.get("fx", {}).get(key, fallback)

static func has_fx_color(desc: Dictionary, key: String) -> bool:
	return desc.get("fx", {}).has(key)

static func validate_all() -> Dictionary:
	reload()
	return {"ok":_errors.is_empty(), "checked":_checked, "errors":_errors.duplicate()}
