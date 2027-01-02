extends RefCounted

const Files = preload("res://scripts/core/cosmetic_files.gd")
const Models = preload("res://scripts/core/cosmetic_glb.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")
const GRIP_CAPABILITIES := {"break":"break_action", "side_feed":"shell_time", "cell":"beam_duration"}
const FIELDS := ["id", "weapon", "name", "author", "description", "sort_order", "title_override",
	"glb", "mount_optic", "grip_profile", "scope_style", "use_glb_materials", "shader"]

# These existing procedural models and their fixed finishes ship with the
# game. A public manifest can neither supply a script nor edit its inputs.
const FACTORY_MODELS := {
	"awp/m200_phantom": {
		"mesh_script": "res://scripts/weapons/phantom_geometry.gd",
		"shader": "res://shaders/m200_phantom.gdshader",
		"shader_params": {"core_color_a":Color("#1ad9ff"),"core_color_b":Color("#3d85ff"),"crest_color":Color("#ff4d6b"),"gold_accent":Color("#f2c24d"),"pulse_speed":4.2},
		"fx": {"muzzle_color":Color("#38d8ff"),"tracer_color":Color("#5ce6ff")},
	},
	"greatsword/frost": {
		"mesh_script": "res://skins/weapons/greatsword/frost/geometry.gd",
		"shader": "res://shaders/melee_enamel.gdshader",
		"shader_params": {"light_color":Color("#50caff")},
		"fx": {"slash_color":Color("#75caff"),"heavy_color":Color("#e6faff")},
	},
	"greatsword/montante": {
		"mesh_script": "res://skins/weapons/greatsword/montante/geometry.gd",
		"shader": "res://shaders/melee_forge.gdshader",
		"shader_params": {},
		"fx": {"slash_color":Color("#a7b3bd18"),"heavy_color":Color("#c7ced327")},
	},
	"katana/kuro": {
		"mesh_script": "res://skins/weapons/katana/kuro/geometry.gd",
		"shader": "res://shaders/melee_forge.gdshader",
		"shader_params": {},
		"fx": {"slash_color":Color("#a7b3bd18"),"heavy_color":Color("#c7ced327")},
	},
	"katana/red_moon": {
		"mesh_script": "res://skins/weapons/katana/red_moon/geometry.gd",
		"shader": "res://shaders/melee_enamel.gdshader",
		"shader_params": {"light_color":Color("#ff2545")},
		"fx": {"slash_color":Color("#ff4566"),"heavy_color":Color("#ffc46a")},
	},
	"spear/ash": {
		"mesh_script": "res://skins/weapons/spear/ash/geometry.gd",
		"shader": "res://shaders/melee_forge.gdshader",
		"shader_params": {},
		"fx": {"slash_color":Color("#a7b3bd18"),"heavy_color":Color("#c7ced327")},
	},
	"spear/jade": {
		"mesh_script": "res://skins/weapons/spear/jade/geometry.gd",
		"shader": "res://shaders/melee_enamel.gdshader",
		"shader_params": {"light_color":Color("#24ffc1")},
		"fx": {"slash_color":Color("#46ffc4"),"heavy_color":Color("#ffda68")},
	},
	"whip/rawhide": {
		"mesh_script": "res://skins/weapons/whip/rawhide/geometry.gd",
		"shader": "res://shaders/melee_forge.gdshader",
		"shader_params": {},
		"fx": {"slash_color":Color("#ad947511"),"heavy_color":Color("#bfaf9718")},
	},
	"whip/thorn": {
		"mesh_script": "res://skins/weapons/whip/thorn/geometry.gd",
		"shader": "res://shaders/melee_enamel.gdshader",
		"shader_params": {"light_color":Color("#ba56ff")},
		"fx": {"slash_color":Color("#bf7dff"),"heavy_color":Color("#f5bfff")},
	},
}

static func prepare(raw: Dictionary, dir: String, wid: String, sid: String) -> String:
	if not Files.valid_id(raw.get("id")) or not raw.get("weapon") is String:
		return "missing or invalid id/weapon"
	if sid in ["default","classic"] or raw.id != sid or raw.weapon != wid:
		return "reserved or mismatched id/weapon"
	if not Files.title(raw.get("name")): return "invalid name"
	for field in raw:
		if field not in FIELDS: return "unknown or forbidden field " + field
	for field in ["author","description","title_override","scope_style","grip_profile","shader","glb"]:
		if not raw.get(field,"") is String: return "expected string for " + field
	if raw.get("author","").length() > 100 or raw.get("description","").length() > 1024: return "metadata too long"
	if raw.get("title_override","") != "" and not Files.title(raw.title_override): return "invalid title_override"
	if not Files.number(raw.get("sort_order",100), -999, 9999): return "invalid sort_order"
	var scope: String = raw.get("scope_style","")
	if scope != "" and (not WeaponSpecs.is_scoped(wid) or scope == "auto" or not Optics.has_id("scope",scope)):
		return "invalid scope for weapon"
	for field in ["mount_optic","use_glb_materials"]:
		if not raw.get(field,false) is bool: return "expected boolean for " + field
	var key := wid + "/" + sid
	if Files.internal(dir) and FACTORY_MODELS.has(key):
		if raw.has("glb") or raw.has("shader") or raw.has("grip_profile") or raw.has("mount_optic"):
			return "cannot replace a built-in procedural model"
		raw.merge(FACTORY_MODELS[key], true)
		if not ResourceLoader.exists(raw.mesh_script) or not ResourceLoader.exists(raw.shader):
			return "missing built-in geometry or shader"
		return ""
	var path := Files.asset(dir, raw.get("glb",""))
	if path.get_extension().to_lower() != "glb": return "a complete GLB model is required"
	if Files.internal(dir):
		if not ResourceLoader.exists(path, "PackedScene"): return "missing GLB scene"
	else:
		if raw.has("shader") or not raw.get("use_glb_materials", true): return "external GLB requires embedded materials"
		if not Models.weapon_scene(path): return "invalid or unsupported self-contained weapon GLB"
	raw.glb = path
	if raw.has("shader"):
		var shader_path := Files.asset(dir,raw.shader)
		if shader_path.get_extension() != "gdshader" or not ResourceLoader.exists(shader_path,"Shader"):
			return "invalid project material"
		raw.shader = shader_path
	var native: bool = raw.get("use_glb_materials",true) and not raw.has("shader")
	if raw.get("mount_optic",false) and (not native or not (WeaponSpecs.is_scoped(wid) or WeaponSpecs.uses_optic_1x(wid))):
		return "mount_optic needs a native GLB on an optic-capable gun"
	var profile: String = raw.get("grip_profile","")
	if profile != "" and (not native or not GRIP_CAPABILITIES.has(profile) or not WeaponSpecs.STATS.get(wid,{}).has(GRIP_CAPABILITIES[profile])):
		return "incompatible grip_profile"
	return ""
