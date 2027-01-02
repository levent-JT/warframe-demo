class_name WeaponSpecs
extends RefCounted

# Centralized, read-only Gen-2 weapon configuration & capability query table (all ranged weapons).
# Single source of truth for weapon attributes, capabilities, optical zoom math, and per-weapon active skins.

const VIEW_FOV := 66.0
const HEADSHOT_MULT := 1.5

const Standard = preload("res://scripts/weapons/definitions/standard_weapons.gd")
const Special = preload("res://scripts/weapons/definitions/special_weapons.gd")
const Shotguns = preload("res://scripts/weapons/definitions/shotguns.gd")
const MeleeDefs = preload("res://scripts/weapons/definitions/melee_weapons.gd")
const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")
const RIFLE_SIGHT = Standard.RIFLE_SIGHT
const SMG_SIGHT = Standard.SMG_SIGHT
const GUN_SPECS = Standard.GUN_SPECS
const KATANA_SPEC = Standard.KATANA_SPEC
const DEFAULT_MELEE := MeleeDefs.DEFAULT_MELEE
const GUN_BUTT_ID := MeleeDefs.GUN_BUTT_ID
const MELEE_ORDER := MeleeDefs.MELEE_ORDER
const MELEE_STATS := MeleeDefs.MELEE_STATS

# Sculpted attachment & tactical hand GLBs
const OPTIC_EOTECH_GLB := "res://assets/weapons/optic_eotech.glb"
const OPTIC_GHOST_GLB := "res://assets/weapons/optic_ghost.glb"
const PEQ15_GLB := "res://assets/weapons/peq15_laser.glb"
const LEFT_HAND_GLB := "res://assets/weapons/fps_left_hand.glb"
const RIGHT_HAND_GLB := "res://assets/weapons/fps_right_hand.glb"
const KATANA_HAND_GLB := "res://assets/weapons/fps_katana_hand.glb"

# Shared clean stylized 1024px PBR texture atlases
const WEAPON_PBR_ALBEDO := "res://assets/weapons/weapon_pbr_albedo.png"
const WEAPON_PBR_NORMAL := "res://assets/weapons/weapon_pbr_normal.png"
const WEAPON_PBR_ROUGHNESS := "res://assets/weapons/weapon_pbr_roughness.png"
const WEAPON_PBR_AO := "res://assets/weapons/weapon_pbr_ao.png"

const HANDS_ALBEDO := "res://assets/weapons/tactical_hands_albedo.png"
const HANDS_NORMAL := "res://assets/weapons/tactical_hands_normal.png"
const HANDS_ROUGHNESS := "res://assets/weapons/tactical_hands_roughness.png"
const HANDS_METALLIC := "res://assets/weapons/tactical_hands_metallic.png"

const HARDWARE_ALBEDO := "res://assets/weapons/tactical_hardware_albedo.png"
const HARDWARE_NORMAL := "res://assets/weapons/tactical_hardware_normal.png"
const HARDWARE_ROUGHNESS := "res://assets/weapons/tactical_hardware_roughness.png"
const HARDWARE_METALLIC := "res://assets/weapons/tactical_hardware_metallic.png"

# Custom Godot 4.4 Forward+ shaders
const HOLO_RETICLE_SHADER := "res://shaders/holo_reticle.gdshader"
const KATANA_SLASH_SHADER := "res://shaders/katana_slash.gdshader"

const DEFAULT_GUN := "m4"
const DEFAULT_SECONDARY := "deagle"
const GUN_ORDER: Array[String] = [
	"awp",
	"barrett",
	"m4",
	"ak",
	"wsp",
	"knell",
	"latron",
	"bow",
	"smart_pistol",
	"deagle",
	"furis",
	"glock",
	"725",
	"sk12",
	"flux",
]

# Active per-weapon skin selection map (gun_id -> skin_id) + backward-compatible lance_skin mirror.
static var weapon_skins: Dictionary = {}
static var lance_skin: String = Skins.DEFAULT_LANCE:
	set(value):
		var v := Skins.validate_lance(value)
		lance_skin = v
		weapon_skins["awp"] = v
static var optic_1x: String = Skins.DEFAULT_OPTIC_1X
static var optic_scope: String = Skins.Optics.AUTO

const LANCE_SKINS = Skins.LANCE_SKINS
const LANCE_SKIN_NAMES = Skins.LANCE_SKIN_NAMES
static var OPTICS_1X: Array[String]:
	get: return Skins.OPTICS_1X
static var OPTIC_1X_NAMES: Dictionary:
	get: return Skins.OPTIC_1X_NAMES

const STATS := {
	"awp": Special.AWP,
	"barrett": Special.BARRETT,
	"m4": Standard.M4,
	"ak": Special.AK,
	"wsp": Standard.WSP,
	"knell": Special.SYBARIS_PRIME,
	"latron": Special.LATRON,
	"bow": Special.BOW,
	"smart_pistol": Special.SMART_PISTOL,
	"deagle": Special.DEAGLE,
	"furis": Special.FURIS,
	"glock": Special.GLOCK,
	"725": Shotguns.DOUBLE,
	"sk12": Shotguns.SK12,
	"flux": Special.FLUX,
}

static var _derived := {}

# --- Active Skin Queries (Generic across ALL primary, secondary & melee weapons) ---
static func get_weapon_skin(gun_id: String) -> String:
	if weapon_skins.has(gun_id):
		return Skins.validate_weapon_skin(gun_id, weapon_skins[gun_id])
	return Skins.initial_skin_for_weapon(gun_id)

static func set_weapon_skin(gun_id: String, skin_id: String) -> String:
	var validated := Skins.validate_weapon_skin(gun_id, skin_id)
	weapon_skins[gun_id] = validated
	if gun_id == "awp":
		lance_skin = validated
	return validated

static func get_skin_descriptor(gun_id: String, override_skin: String = "") -> Dictionary:
	var sid := Skins.validate_weapon_skin(gun_id, override_skin) if override_skin != "" else get_weapon_skin(gun_id)
	return Skins.get_skin_descriptor(gun_id, sid)

static func has_skin_fx_color(gun_id: String, key: String, override_skin: String = "") -> bool:
	if not (STATS.has(gun_id) or MELEE_STATS.has(gun_id)):
		return false
	return Skins.Registry.has_fx_color(get_skin_descriptor(gun_id, override_skin), key)

static func get_skin_fx_color(gun_id: String, key: String, fallback: Color, override_skin: String = "") -> Color:
	if not (STATS.has(gun_id) or MELEE_STATS.has(gun_id)):
		return fallback
	return Skins.Registry.resolve_fx_color(get_skin_descriptor(gun_id, override_skin), key, fallback)

# --- Weapon Capability Queries (Data-Driven, Zero Scattered ID Hardcoding) ---
static func get_gun_stats(id: String) -> Dictionary:
	return STATS.get(id, Standard.M4)

static func pellet_count(id: String) -> int:
	return int(STATS[id].pellets) if STATS.has(id) else 1

static func is_pistol(id: String) -> bool:
	return bool(STATS.get(id, {}).get("pistol", false))

static func is_scoped(id: String) -> bool:
	return bool(STATS.get(id, {}).get("scoped", false))

static func is_bolt_action(id: String) -> bool:
	return bool(STATS.get(id, {}).get("bolt_action", false))

static func is_bow(id: String) -> bool:
	return bool(STATS.get(id, {}).get("bow", false))

static func is_smart_aim(id: String) -> bool:
	return bool(STATS.get(id, {}).get("smart_aim", false))

static func smart_range(id: String) -> float:
	return float(get_gun_stats(id).get("smart_range", 0.0))

static func is_heavy_caliber(id: String) -> bool:
	return bool(STATS.get(id, {}).get("heavy_caliber", false))

static func is_ai_heavy(id: String) -> bool:
	return bool(STATS.get(id, {}).get("ai_heavy", false))

static func has_recoil(id: String) -> bool:
	return bool(STATS.get(id, {}).get("has_recoil", false))

static func is_secondary(id: String) -> bool:
	return String(STATS.get(id, {}).get("slot_type", "primary")) == "secondary"

static func scope_style(id: String) -> String:
	if not is_scoped(id):
		return "classic"
	if optic_scope != Skins.Optics.AUTO and Skins.Optics.has_id("scope", optic_scope):
		return optic_scope
	var skin_scope := String(get_skin_descriptor(id).get("scope_style", ""))
	if skin_scope != "" and skin_scope != Skins.Optics.AUTO and Skins.Optics.has_id("scope", skin_scope):
		return skin_scope
	return String(STATS.get(id, {}).get("scope_style", "classic"))

static func spread(id: String, ads: float) -> float:
	var stats := get_gun_stats(id)
	return lerpf(float(stats.spread_hip), float(stats.spread_ads), clampf(ads, 0.0, 1.0))

static func dynamic_spread(id: String, ads: float, h_speed: float, airborne: bool, crouching: bool, bloom: float) -> float:
	var stats := get_gun_stats(id)
	var a := clampf(ads, 0.0, 1.0)
	var hip := 1.0 - a
	# Full ADS removes aim error. Multi-pellet rounds retain their intrinsic cone.
	if hip <= 0.001:
		return float(stats.spread_ads)
	var base: float = lerpf(float(stats.spread_hip), float(stats.spread_ads), a)
	var move_ratio := clampf(h_speed / 9.6, 0.0, 1.45)
	var move_pen := float(stats.get("hip_move_pen", 0.016)) * move_ratio
	var air_pen := float(stats.get("hip_air_pen", 0.022)) if airborne else 0.0
	var bloom_pen := float(stats.get("hip_bloom", 0.020)) * clampf(bloom, 0.0, 1.0)
	var stance_mult := 0.78 if (crouching and not airborne) else 1.0
	return (base + (move_pen + air_pen + bloom_pen) * hip) * lerpf(stance_mult, 1.0, a)

# Per-weapon distances are metres. falloff_min is the retained fraction, not the loss.
static func falloff_multiplier(stats: Dictionary, distance_m: float) -> float:
	if stats.has("falloff_steps"):
		var factor := 1.0
		for threshold: Vector2 in stats.falloff_steps:
			if distance_m < threshold.x:
				break
			factor = threshold.y
		return factor
	var retained := float(stats.get("falloff_min", 1.0))
	if retained >= 1.0 or retained < 0.0 or not is_finite(retained):
		return 1.0
	var start_m := float(stats.get("falloff_start", -1.0))
	var end_m := float(stats.get("falloff_end", -1.0))
	if start_m < 0.0 or end_m <= start_m or not is_finite(start_m) or not is_finite(end_m):
		return 1.0
	if distance_m <= start_m:
		return 1.0
	if distance_m >= end_m:
		return retained
	return lerpf(1.0, retained, (distance_m - start_m) / (end_m - start_m))

# Charge replaces only the base damage. Headshot and AI modifiers apply after distance.
static func damage_at(id: String, distance_m: float, override_damage: float = -1.0, is_head: bool = false) -> float:
	var stats := get_gun_stats(id)
	var base := override_damage if override_damage >= 0.0 else float(stats.damage)
	var damage := base * falloff_multiplier(stats, distance_m)
	return damage * headshot_mult(id) if is_head else damage

static func headshot_mult(_id: String) -> float:
	return HEADSHOT_MULT

static func uses_optic_1x(id: String) -> bool:
	return Skins.uses_optic_1x(id)

static func optic_1x_index(optic_id: String = "") -> int:
	return Skins.optic_1x_index(optic_1x if optic_id == "" else optic_id)

static func zoom_multiplier(gun_id: String, glide: bool = false) -> float:
	var stats: Dictionary = STATS.get(gun_id, Standard.M4)
	var mult := float(stats.get("zoom_mult", 1.25))
	if glide and not bool(stats.get("scoped", false)):
		return maxf(mult, 1.18)
	return mult

static func ads_vfov(gun_id: String, base_fov: float, glide: bool = false) -> float:
	var mult := maxf(1.0, zoom_multiplier(gun_id, glide))
	var vfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov * 0.5)) / mult))
	return clampf(vfov, 18.0, base_fov)

static func zoom(gun_id: String, glide: bool) -> float:
	return maxf(0.0, 74.0 - ads_vfov(gun_id, 74.0, glide))

static func ads_duration(gun_id: String) -> float:
	return float(STATS.get(gun_id, Standard.M4).get("ads_time", 0.155))

static func is_melee(id: String) -> bool:
	return id == "blade" or MELEE_STATS.has(id)

static func is_melee_weapon(id: String) -> bool:
	return MELEE_STATS.has(id)

static func is_gun_butt(id: String) -> bool:
	return id == GUN_BUTT_ID

static func resolve_melee_id(id: String) -> String:
	if id == GUN_BUTT_ID:
		return GUN_BUTT_ID
	if MELEE_STATS.has(id):
		return id
	return DEFAULT_MELEE

static func get_melee_stats(id: String = DEFAULT_MELEE) -> Dictionary:
	return MeleeDefs.get_stats(id)

static func get_melee_title(id: String = DEFAULT_MELEE, skin_id := "") -> String:
	if MELEE_STATS.has(id):
		var title_override := String(get_skin_descriptor(id, skin_id).get("title_override", ""))
		if title_override != "":
			return title_override
	return String(get_melee_stats(id).get("title", "长匕首"))

static func get_melee_short_name(id: String = DEFAULT_MELEE) -> String:
	return String(get_melee_stats(id).get("short_name", "长匕首"))

static func get_melee_tip_offset(id: String = DEFAULT_MELEE) -> Vector3:
	return get_melee_stats(id).get("tip_offset", Vector3(0.0, -0.018, -0.560)) as Vector3

static func get_gun_title(gun_id: String, skin_id := "") -> String:
	var title_override := String(get_skin_descriptor(gun_id, skin_id).get("title_override", ""))
	if title_override != "":
		return title_override
	return String(STATS.get(gun_id, Standard.M4).title)

static func get_gun_spec(gun_id: String) -> Dictionary:
	if GUN_SPECS.has(gun_id):
		return GUN_SPECS[gun_id]
	if not _derived.has(gun_id):
		var stats: Dictionary = STATS.get(gun_id, Standard.M4)
		var spec: Dictionary = GUN_SPECS[DEFAULT_GUN].duplicate()
		spec.erase("fittings")
		spec.erase("atlas")
		spec.peq_enabled = false
		if not uses_optic_1x(gun_id):
			spec.optic_type = "integral"
		var pistol := bool(stats.get("pistol", false))
		var bow := bool(stats.get("bow", false))
		if pistol:
			spec.front_grip = Vector3(-0.032, -0.026, 0.11)
			spec.hip_pos = Vector3(0.142, -0.206, -0.405)
			spec.sight = Vector3(0.0, 0.146, 0.042)
			spec.ads_depth = 0.464
			spec.bolt_travel = 0.039
			spec.mag_drop = stats.get("vm_mag_drop", Vector3(0.0,-0.183,0.076))
			spec.muzzle_scale = 0.56
			spec.muzzle_light_energy = 0.62
		elif bow:
			spec.front_grip = Vector3(-0.012, 0.058, -0.202)
			spec.rear_grip = Vector3(0.0, 0.086, 0.065)
			spec.hip_pos = Vector3(0.156, -0.228, -0.460)
			spec.ads_depth = 0.456
			spec.muzzle_scale = 0.0
			spec.muzzle_light_energy = 0.0
		else:
			spec.front_grip = Vector3(0.0, 0.054, -0.185)
		spec.sight = stats.get("vm_sight", spec.sight)
		spec.muzzle_offset = Vector3(0.0, 0.086, -float(stats.get("length", 0.45)))
		var kick_scale := clampf(float(stats.get("kick", 0.002)) / 0.0024, 0.55, 2.8)
		spec.kick_rot = (spec.kick_rot as Vector3) * kick_scale
		spec.kick_pos = (spec.kick_pos as Vector3) * clampf(kick_scale, 0.65, 2.0)
		_derived[gun_id] = spec
	return _derived[gun_id]
