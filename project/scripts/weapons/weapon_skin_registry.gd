extends RefCounted

# Open Drop-In Weapon Skin Auto-Discovery Registry.
# Scans res://skins/weapons/<weapon_id>/<skin_id>/skin.json at startup (compatible with
# both local play and exported .pck releases). Zero central registration edits required:
# each contributor drops one self-contained folder per skin with zero merge conflicts.

const SKINS_ROOT := "res://skins/weapons"
const MeleeDefs = preload("res://scripts/weapons/definitions/melee_weapons.gd")
const Palette = preload("res://scripts/weapons/weapon_skin_palette.gd")

const FIREARM_IDS: Array[String] = [
	"awp", "barrett", "m4", "ak", "wsp", "knell",
	"latron", "bow", "smart_pistol", "deagle", "furis", "glock", "725", "sk12", "flux",
]
const GRIP_CAPABILITIES := {"break": "break_action", "side_feed": "shell_time", "cell": "beam_duration"}
const ALLOWED_SCOPE_STYLES: Array[String] = ["", "classic", "phantom", "orokin"]
const ALLOWED_TOP_KEYS: Array[String] = [
	"id", "weapon", "name", "author", "description", "sort_order", "title_override",
	"enamel", "light_color", "palette", "shader", "shader_params",
	"mesh_script", "glb", "glb_scale", "glb_offset", "glb_rot_deg",
	"grip_profile", "use_glb_materials", "mount_optic", "scope_style", "fx",
]
const FORBIDDEN_STAT_KEYS: Array[String] = [
	"damage", "rpm", "effective_rpm", "mag", "reload", "spread", "spread_hip", "spread_ads",
	"zoom_mult", "ads_time", "reach", "mobility", "hp", "shield", "hs_mult",
	"falloff_start", "falloff_end", "falloff_min", "falloff_steps",
	"pellets", "uncapped", "shell_time", "reload_start", "tactical_reload", "ammo_cost",
	"beam_duration", "beam_hz", "beam_damage",
]

static var _loaded := false
static var _catalog: Dictionary = {} # weapon_id -> Array[Dictionary]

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
		"enamel": "",
		"light_color": "",
		"palette": {},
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
	for wid: String in all_weapon_ids():
		_catalog[wid] = [make_default_descriptor(wid)]

	var root_dir := DirAccess.open(SKINS_ROOT)
	if root_dir == null:
		_loaded = true
		return

	for wid: String in _sorted_subdirs(root_dir):
		if not is_valid_weapon(wid):
			continue
		var w_path := SKINS_ROOT + "/" + wid
		var w_dir := DirAccess.open(w_path)
		if w_dir == null:
			continue
		var extras: Array[Dictionary] = []
		var seen_ids := {default_skin_id(wid): true}
		for skin_folder: String in _sorted_subdirs(w_dir):
			var skin_dir := w_path + "/" + skin_folder
			var manifest_path := skin_dir + "/skin.json"
			if not FileAccess.file_exists(manifest_path):
				continue
			var parsed := _load_manifest(manifest_path, wid, skin_folder, skin_dir)
			if parsed.is_empty():
				continue
			var sid := String(parsed["id"])
			if seen_ids.has(sid):
				push_warning("WeaponSkinRegistry: duplicate skin id '%s' for '%s' ignored." % [sid, wid])
				continue
			seen_ids[sid] = true
			extras.append(parsed)
		extras.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var oa := int(a.get("sort_order", 100))
			var ob := int(b.get("sort_order", 100))
			return oa < ob if oa != ob else String(a["id"]) < String(b["id"])
		)
		var list: Array = _catalog[wid]
		for entry: Dictionary in extras:
			list.append(entry)
	_loaded = true

static func get_skins_for_weapon(weapon_id: String) -> Array:
	ensure_loaded()
	if _catalog.has(weapon_id):
		return _catalog[weapon_id]
	return [make_default_descriptor(weapon_id)]

static func get_descriptor(weapon_id: String, skin_id: String) -> Dictionary:
	var list := get_skins_for_weapon(weapon_id)
	for item: Dictionary in list:
		if String(item.get("id", "")) == skin_id:
			return item
	return list[0]

static func has_custom_visual(desc: Dictionary) -> bool:
	if bool(desc.get("is_default", false)):
		return false
	return (
		not (desc.get("palette", {}) as Dictionary).is_empty()
		or String(desc.get("shader", "")) != ""
		or String(desc.get("mesh_script", "")) != ""
		or String(desc.get("glb", "")) != ""
		or String(desc.get("light_color", "")) != ""
		or String(desc.get("enamel", "")) != ""
	)

static func resolve_fx_color(desc: Dictionary, key: String, fallback: Color) -> Color:
	var fx: Variant = desc.get("fx", {})
	if fx is Dictionary and (fx as Dictionary).has(key):
		return Palette.parse_color((fx as Dictionary)[key], fallback)
	return fallback

static func has_fx_color(desc: Dictionary, key: String) -> bool:
	var fx: Variant = desc.get("fx", {})
	return fx is Dictionary and (fx as Dictionary).has(key) and String((fx as Dictionary)[key]).strip_edges() != ""

# Forward palette & shader helper calls so callers only preload WeaponSkinRegistry.
static func parse_color(raw: Variant, fallback: Color = Color.WHITE) -> Color:
	return Palette.parse_color(raw, fallback)

static func apply_shader_params(mat: ShaderMaterial, desc: Dictionary) -> void:
	Palette.apply_shader_params(mat, desc)

static func remap_vertex_colors(src_mesh: ArrayMesh, palette: Dictionary) -> ArrayMesh:
	return Palette.remap_vertex_colors(src_mesh, palette)

static func build_glb_material_overrides(base_mats: Dictionary, desc: Dictionary) -> Dictionary:
	return Palette.build_glb_material_overrides(base_mats, desc)

static func _load_manifest(path: String, expected_weapon: String, folder_id: String, skin_dir: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_warning("WeaponSkinRegistry: invalid JSON in %s" % path)
		return {}
	var raw := parsed as Dictionary
	var sid := String(raw.get("id", folder_id)).strip_edges()
	if sid == "" or sid != folder_id:
		push_warning("WeaponSkinRegistry: skin id '%s' must match folder '%s' (%s)" % [sid, folder_id, path])
		return {}
	var wid := String(raw.get("weapon", expected_weapon)).strip_edges()
	if wid != expected_weapon:
		push_warning("WeaponSkinRegistry: weapon '%s' must match folder '%s' (%s)" % [wid, expected_weapon, path])
		return {}

	var scope := String(raw.get("scope_style", "")).strip_edges()
	if not (scope in ALLOWED_SCOPE_STYLES):
		scope = ""

	# Check the file once per scan, including when choosing a skin each frame.
	var glb_path := Palette.resolve_asset_path(skin_dir, String(raw.get("glb", "")))
	var mesh_path := Palette.resolve_asset_path(skin_dir, String(raw.get("mesh_script", "")))
	var pal_out: Dictionary = (raw["palette"] as Dictionary).duplicate(true) if raw.get("palette") is Dictionary else {}
	var sp_out: Dictionary = (raw["shader_params"] as Dictionary).duplicate(true) if raw.get("shader_params") is Dictionary else {}
	var fx_out: Dictionary = (raw["fx"] as Dictionary).duplicate(true) if raw.get("fx") is Dictionary else {}

	return {
		"id": sid,
		"weapon": wid,
		"name": String(raw.get("name", sid)).strip_edges(),
		"author": String(raw.get("author", "")).strip_edges(),
		"description": String(raw.get("description", "")).strip_edges(),
		"sort_order": int(raw.get("sort_order", 100)),
		"title_override": String(raw.get("title_override", "")).strip_edges(),
		"is_default": false,
		"base_dir": skin_dir,
		"enamel": String(raw.get("enamel", "")).strip_edges(),
		"light_color": String(raw.get("light_color", "")).strip_edges(),
		"palette": pal_out,
		"shader": Palette.resolve_asset_path(skin_dir, String(raw.get("shader", ""))),
		"shader_params": sp_out,
		"mesh_script": mesh_path,
		"mesh_available": mesh_path != "" and ResourceLoader.exists(mesh_path),
		"glb": glb_path,
		"grip_profile": String(raw.get("grip_profile", "")),
		"glb_available": glb_path != "" and ResourceLoader.exists(glb_path),
		"glb_scale": clampf(float(raw.get("glb_scale", 1.0)), 0.05, 10.0),
		"glb_offset": Palette.parse_vec3(raw.get("glb_offset"), Vector3.ZERO),
		"glb_rot_deg": Palette.parse_vec3(raw.get("glb_rot_deg"), Vector3.ZERO),
		"use_glb_materials": bool(raw.get("use_glb_materials", true)),
		"mount_optic": bool(raw.get("mount_optic", false)),
		"scope_style": scope,
		"fx": fx_out,
	}

static func _sorted_subdirs(dir: DirAccess) -> Array[String]:
	var names: Array[String] = []
	dir.list_dir_begin()
	while true:
		var item := dir.get_next()
		if item == "":
			break
		if dir.current_is_dir() and not item.begins_with(".") and not item.begins_with("_"):
			names.append(item)
	dir.list_dir_end()
	names.sort()
	return names

# Lightweight headless validator for contributors & MR self-checks.
static func validate_all() -> Dictionary:
	var errors: Array[String] = []
	var checked := 0
	var root_dir := DirAccess.open(SKINS_ROOT)
	if root_dir == null:
		return {"ok": true, "checked": 0, "errors": errors}

	for wid: String in _sorted_subdirs(root_dir):
		if not is_valid_weapon(wid):
			errors.append("Unknown weapon folder '%s' under %s" % [wid, SKINS_ROOT])
			continue
		var w_dir := DirAccess.open(SKINS_ROOT + "/" + wid)
		if w_dir == null:
			continue
		for folder: String in _sorted_subdirs(w_dir):
			var sdir := SKINS_ROOT + "/" + wid + "/" + folder
			var mpath := sdir + "/skin.json"
			if not FileAccess.file_exists(mpath):
				errors.append("Missing skin.json in %s" % sdir)
				continue
			checked += 1
			var f := FileAccess.open(mpath, FileAccess.READ)
			var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
			if f != null:
				f.close()
			if not (parsed is Dictionary):
				errors.append("Invalid JSON syntax: %s" % mpath)
				continue
			var raw := parsed as Dictionary
			for k: String in raw.keys():
				if k in FORBIDDEN_STAT_KEYS:
					errors.append("Forbidden gameplay stat field '%s' in %s (skins are cosmetic only)" % [k, mpath])
				elif not (k in ALLOWED_TOP_KEYS):
					errors.append("Unknown top-level field '%s' in %s" % [k, mpath])
			if String(raw.get("id", "")) != folder:
				errors.append("'id' must match folder name '%s' in %s" % [folder, mpath])
			if String(raw.get("weapon", "")) != wid:
				errors.append("'weapon' must match parent folder '%s' in %s" % [wid, mpath])
			if String(raw.get("name", "")).strip_edges() == "":
				errors.append("Missing display 'name' in %s" % mpath)
			var profile := String(raw.get("grip_profile", ""))
			if profile != "" and not GRIP_CAPABILITIES.has(profile):
				errors.append("Invalid grip_profile '%s' in %s" % [profile, mpath])
			var sc := String(raw.get("scope_style", ""))
			if sc != "" and not (sc in ALLOWED_SCOPE_STYLES):
				errors.append("Invalid scope_style '%s' in %s" % [sc, mpath])
			for asset_key: String in ["shader", "mesh_script", "glb"]:
				var rel := String(raw.get(asset_key, "")).strip_edges()
				if rel == "":
					continue
				var full := Palette.resolve_asset_path(sdir, rel)
				if full == "" or not ResourceLoader.exists(full):
					errors.append("Asset '%s' not found (%s) in %s" % [rel, asset_key, mpath])
	return {"ok": errors.is_empty(), "checked": checked, "errors": errors}
