class_name WeaponSpecs
extends RefCounted

# Centralized, read-only Gen-2 weapon configuration table:
# Native-axis articulated GLB mounts, clean stylized PBR atlases, sight & ADS optical
# coordinates, PEQ-15 rails, articulated part travel specs, and 6-DOF recoil impulses.

const VIEW_FOV := 66.0

const Standard = preload("res://scripts/weapons/definitions/standard_weapons.gd")
const Special = preload("res://scripts/weapons/definitions/special_weapons.gd")
const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")
const RIFLE_SIGHT = Standard.RIFLE_SIGHT
const SMG_SIGHT = Standard.SMG_SIGHT
const PUMP_SIGHT = Standard.PUMP_SIGHT
const GUN_SPECS = Standard.GUN_SPECS
const KATANA_SPEC = Standard.KATANA_SPEC

# Pump-action shotgun rack timing & travel
const PUMP_CYCLE_DURATION := 0.60
const PUMP_RACK_AUDIO_TIME := 0.19
const PUMP_EJECT_TIME := 0.26
const PUMP_TRAVEL := 0.075

# Sculpted attachment & tactical hand GLBs
const OPTIC_EOTECH_GLB := "res://assets/weapons/optic_eotech.glb"
const OPTIC_GHOST_GLB := "res://assets/weapons/optic_ghost.glb"
const PEQ15_GLB := "res://assets/weapons/peq15_laser.glb"
const SHOTGUN_FOREND_GLB := "res://assets/weapons/shotgun_forend.glb"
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

# Custom Godot 4.4 Forward Mobile shaders
const HOLO_RETICLE_SHADER := "res://shaders/holo_reticle.gdshader"
const KATANA_SLASH_SHADER := "res://shaders/katana_slash.gdshader"

const GUN_ORDER: Array[String] = ["carbine", "shotgun", "smg", "warden", "chime", "lance", "kite", "triad", "breach", "cyclone", "loom"]
static var lance_skin: String = Skins.DEFAULT_LANCE
static var optic_1x: String = Skins.DEFAULT_OPTIC_1X
const LANCE_SKINS = Skins.LANCE_SKINS
const LANCE_SKIN_NAMES = Skins.LANCE_SKIN_NAMES
const OPTICS_1X = Skins.OPTICS_1X
const OPTIC_1X_NAMES = Skins.OPTIC_1X_NAMES
const STATS := {
	"carbine": Standard.CARBINE,
	"shotgun": Standard.SHOTGUN,
	"smg": Standard.SMG,
	"warden": Special.WARDEN,
	"chime": Special.CHIME,
	"lance": Special.LANCE,
	"kite": Special.KITE,
	"triad": Special.TRIAD,
	"breach": Special.BREACH,
	"cyclone": Special.CYCLONE,
	"loom": Special.LOOM,
}

static var _derived := {}

static func pellet_count(id: String) -> int:
	return STATS[id].pellets if STATS.has(id) else 1

static func spread(id: String, ads: float) -> float:
	var stats: Dictionary = STATS.get(id, Standard.SHOTGUN)
	return lerpf(float(stats.spread_hip), float(stats.spread_ads), ads)

static func dynamic_spread(id: String, ads: float, h_speed: float, airborne: bool, crouching: bool, bloom: float) -> float:
	var stats: Dictionary = STATS.get(id, Standard.CARBINE)
	var base: float = lerpf(float(stats.spread_hip), float(stats.spread_ads), ads)
	var hip: float = 1.0 - clampf(ads, 0.0, 1.0)
	if hip <= 0.001:
		var ads_bloom := 0.0 if String(stats.pattern) == "scope" else (0.0035 * bloom if String(stats.fire_mode) == "auto" else 0.0015 * bloom)
		return base + ads_bloom
	var move_ratio := clampf(h_speed / 9.6, 0.0, 1.45)
	var move_pen := float(stats.get("hip_move_pen", 0.016)) * move_ratio
	var air_pen := float(stats.get("hip_air_pen", 0.022)) if airborne else 0.0
	var bloom_pen := float(stats.get("hip_bloom", 0.024)) * clampf(bloom, 0.0, 1.0)
	var stance_mult := 0.78 if (crouching and not airborne) else 1.0
	return (base + (move_pen + air_pen + bloom_pen) * hip) * lerpf(stance_mult, 1.0, ads)

static func damage_at(id: String, distance_m: float) -> float:
	var stats: Dictionary = STATS.get(id, Standard.CARBINE)
	var base: float = float(stats.damage)
	var d0: float = float(stats.get("falloff_start", 25.0))
	var d1: float = float(stats.get("falloff_end", 60.0))
	var min_mult: float = float(stats.get("falloff_min", 0.6))
	if distance_m <= d0 or d1 <= d0:
		return base
	var t := clampf((distance_m - d0) / (d1 - d0), 0.0, 1.0)
	return base * lerpf(1.0, min_mult, t)

static func headshot_mult(id: String) -> float:
	var stats: Dictionary = STATS.get(id, Standard.CARBINE)
	return float(stats.get("hs_mult", 2.0))

static func uses_optic_1x(id: String) -> bool:
	return Skins.uses_optic_1x(id)

static func optic_1x_index(optic_id: String = "") -> int:
	return Skins.optic_1x_index(optic_1x if optic_id == "" else optic_id)

static func zoom(gun_id: String, glide: bool) -> float:
	return 11.0 if glide else float(STATS[gun_id].zoom)

static func get_gun_title(gun_id: String) -> String:
	if gun_id == "lance" and lance_skin == "m200_phantom":
		return "M200-幻影  狙击枪"
	return String(STATS[gun_id].title)

static func get_gun_spec(gun_id: String) -> Dictionary:
	if GUN_SPECS.has(gun_id):
		return GUN_SPECS[gun_id]
	if not _derived.has(gun_id):
		var spec: Dictionary = GUN_SPECS["carbine"].duplicate()
		spec.peq_enabled = false
		spec.optic_type = "integral"
		spec.front_grip = Vector3(-0.035, -0.028, 0.10) if gun_id == "chime" else Vector3(0, 0.054, -0.18)
		spec.muzzle_offset = Vector3(0, 0.086, -float(STATS[gun_id].length))
		spec.kick_rot *= float(STATS[gun_id].kick) / 0.011
		_derived[gun_id] = spec
	return _derived[gun_id]
