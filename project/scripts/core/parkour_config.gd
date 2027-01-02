class_name ParkourConfig
extends RefCounted

# ==============================================================================
# CS2 / CS:GO Standard Mouse Sensitivity Constants
#   m_yaw = 0.022 degrees per mouse count (exact Source / Source 2 standard!)
#   ADS scaling = (ads_vfov / base_vfov) * cs_zoom_sensitivity_ratio
#   Base vertical FOV 74° = CS2 exact 16:9 native 106.26° horizontal FOV!
# ==============================================================================
const CS_M_YAW_DEG := 0.022

var cs_sensitivity: float = 1.0          # Exact CS sensitivity (e.g. 0.8 ~ 2.5 @ 800 DPI)
var cs_zoom_ratio: float = 1.0           # Exact CS zoom_sensitivity_ratio_mouse (1.0 default, 0.82 = focal match)
var base_fov: float = 74.0:              # Vertical FOV: 65-120 deg (74 deg ≈ 106.3 deg 16:9 CS2 native)
	set(value):
		base_fov = clampf(value, 65.0, 120.0)
var max_speed_fov_bonus := 9.2
var bullet_jump_fov_kick := 6.8
var auto_sprint: bool = false

# Warframe Conclave Mobility & Survivability Trade-off:
# Sprint and vertical bullet jump are calibrated at the balanced tier.
const MOBILITY_MIN := 0.6
const MOBILITY_MAX := 1.2
const MOBILITY_STEP := 0.1
const DEFAULT_MOBILITY := 0.9
const DEFAULT_SPRINT_SPEED := 8.0
const DEFAULT_VERTICAL_BULLET_JUMP_HEIGHT := 10.0
const BASE_HEALTH := 100.0
const BASE_SHIELD := 100.0
const HEALTH_PER_TENTH_MOBILITY := 25.0
const SHIELD_REGEN_DELAY := 5.0
const SHIELD_REGEN_RATE := 30.0

static func snap_mobility(value: float) -> float:
	if not is_finite(value):
		return DEFAULT_MOBILITY
	return clampf(snappedf(value, MOBILITY_STEP), MOBILITY_MIN, MOBILITY_MAX)

static func health_for_mobility(mob: float) -> float:
	var tier := roundi((snap_mobility(mob) - DEFAULT_MOBILITY) / MOBILITY_STEP)
	return BASE_HEALTH - tier * HEALTH_PER_TENTH_MOBILITY

var mobility := DEFAULT_MOBILITY:
	set(value):
		mobility = snap_mobility(value)

func get_max_health() -> float:
	return health_for_mobility(mobility)

var gravity: float = 23.0
# Warframe Aim Glide: exact 3.0s base duration (6.0s Wall Latch on shared hangtime pool).
# Smoothly damps excess upward velocity to hover/glide horizontally, arrests falls cleanly,
# and drops back to 100% gravity immediately when hangtime expires.
var aim_glide_gravity_scale: float = 0.14
var aim_glide_max_fall_speed: float = 1.25
var aim_glide_upward_soft_cap: float = 2.6
var aim_glide_upward_damp: float = 6.8
var aim_glide_duration: float = 3.0
var air_control_accel: float:
	get: return 34.0 * mobility
var air_drag: float = 0.16

# Ground locomotion (Warframe Conclave: base walk/sprint varies mildly across frames; parkour scales 1:1)
var walk_speed: float:
	get: return 6.2 * (1.0 + (mobility - 1.0) * 0.25)
var sprint_speed: float:
	get: return DEFAULT_SPRINT_SPEED * (1.0 + (mobility - DEFAULT_MOBILITY) * 0.35)
var crouch_speed: float:
	get: return 3.8 * (1.0 + (mobility - 1.0) * 0.25)
var ground_accel: float = 25.0
var ground_friction: float = 11.4

# Slide (Alt — exact Warframe Conclave scaling: speed scales 1:1, friction scales inversely!)
var slide_boost_speed: float:
	get: return 14.8 * mobility
var air_slide_boost_speed: float:
	get: return 13.8 * mobility
var air_slide_boost_add: float:
	get: return 2.2 * mobility
var slide_min_speed: float:
	get: return 3.8 * mobility
var slide_friction: float:
	get: return clampf(1.85 / mobility, 1.30, 2.70)
var slide_floor_drag: float:
	get: return clampf(3.8 / mobility, 2.7, 5.5)
var slide_slope_accel: float:
	get: return 32.0 * mobility
# Warframe slide burst internal CD prevents rapid crouch-tap speed stacking while still allowing sliding anytime.
var slide_boost_cooldown: float = 0.50

# Jumps & Bullet Jump (Alt + Space — Bullet Jump scales 1:1 with Conclave Mobility!)
var jump_speed: float:
	get: return 9.8 * lerpf(1.0, sqrt(mobility), 0.35)
var double_jump_up_speed: float:
	get: return 10.6 * sqrt(mobility)
var double_jump_preserve_ratio: float = 0.99
var bullet_jump_speed: float:
	get: return 21.0 * mobility
var bullet_jump_momentum_inherit: float = 0.24
var bullet_jump_max_speed: float:
	get: return 27.5 * mobility
var bullet_jump_loft: float = 0.285
# Warframe Bullet Jump internal re-trigger cooldown (prevents floor/ramp/ceiling BJ spam while keeping normal chains effortless).
var bullet_jump_cooldown: float = 0.45

func vertical_bullet_jump_speed(dt: float) -> float:
	# AirControlSolver applies gravity before the first displacement. Offset
	# half a step so the 32 Hz and 240 Hz trajectories reach the same apex.
	var speed := sqrt(2.0 * gravity * DEFAULT_VERTICAL_BULLET_JUMP_HEIGHT)
	return speed * (mobility / DEFAULT_MOBILITY) + 0.5 * gravity * dt

# Roll / Backflip (Backspring) / Side Roll (Sidespring) — exact WF timings & once-per-air-phase rule
var roll_speed: float:
	get: return 17.0 * mobility
var roll_air_boost: float:
	get: return 2.2 * mobility
var roll_backflip_speed: float:
	get: return 13.6 * mobility
var roll_backflip_up_speed: float:
	get: return 5.4 * sqrt(mobility)
var roll_side_speed: float:
	get: return 14.4 * mobility
var roll_side_up_speed: float:
	get: return 1.65 * sqrt(mobility)
var roll_duration: float = 0.44
var roll_backflip_duration: float = 0.46
var roll_side_duration: float = 0.40
var roll_cooldown: float = 0.0

# Wall Hop & Wall Latch
var wall_hop_up_speed: float:
	get: return 7.4 * sqrt(mobility)
var wall_hop_climb_up_speed: float:
	get: return 13.8 * sqrt(mobility)
var wall_hop_forward_speed: float:
	get: return 15.6 * mobility
var wall_hop_push_out: float = 4.2
var wall_hop_hold_push: float = 0.85
var wall_hop_interval: float = 0.22
var wall_latch_duration: float = 6.0

# Forgiveness & Feel
var coyote_time: float = 0.15
var input_buffer_time: float = 0.16
var crouch_jump_grace: float = 0.22
var jump_to_bj_grace: float = 0.055
# Warframe exact Hard Landing threshold (20 m/s downward impact) & recovery stagger (negated by Slide / Roll / Aim Glide / Double Jump).
var hard_landing_velocity: float:
	get: return 20.0
var hard_landing_duration: float = 0.42

var hero := "keqing"
var character_id := "default" # The active loadout owns persistence.
const GRAPHICS_SCHEMA := 2
const WeaponSkins = preload("res://scripts/weapons/definitions/weapon_skins.gd")
var lance_skin := WeaponSkins.DEFAULT_LANCE
var optic_1x := WeaponSkins.DEFAULT_OPTIC_1X
var graphics_level := 1
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
var sfx_volume: float = 1.0:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)
var muted: bool = false

const SLIDERS := [
	{"key":"mobility", "label":"机动性 (±0.1 ∓25血)", "group":"移动", "min":MOBILITY_MIN,"max":MOBILITY_MAX,"step":MOBILITY_STEP,"unit":"×"},
	{"key":"auto_sprint", "label":"自动冲刺", "group":"移动", "bool":true},
	{"key":"cs_sensitivity", "label":"鼠标灵敏度", "group":"瞄准", "min":0.1,"max":6.0,"step":0.01,"unit":""},
	{"key":"cs_zoom_ratio", "label":"开镜倍率", "group":"瞄准", "min":0.4,"max":1.5,"step":0.02,"unit":"×"},
	{"key":"base_fov", "label":"视野 (65–120)", "group":"视角", "min":65.0,"max":120.0,"step":1.0,"unit":"°"}
]

func get_cs_rad_per_count(ads_blend: float, ads_vfov_ratio: float) -> float:
	# Exact CS:GO / CS2 formula:
	#   hipfire: cs_sensitivity * 0.022 deg/count (100% invariant to sprint/bullet-jump FOV!)
	#   ADS zoom: scaled smoothly by (ads_vfov / base_vfov) * cs_zoom_ratio
	var base_rad := deg_to_rad(cs_sensitivity * CS_M_YAW_DEG)
	if ads_blend <= 0.001:
		return base_rad
	var zoom_scale := clampf(ads_vfov_ratio * cs_zoom_ratio, 0.2, 1.5)
	return base_rad * lerpf(1.0, zoom_scale, ads_blend)

func get_cm_per_360(dpi: float = 800.0) -> float:
	var counts_per_360 := 360.0 / maxf(0.001, cs_sensitivity * CS_M_YAW_DEG)
	return (counts_per_360 / dpi) * 2.54

func reset_defaults() -> void:
	mobility = DEFAULT_MOBILITY
	cs_sensitivity = 1.0
	cs_zoom_ratio = 1.0
	base_fov = 74.0
	auto_sprint = false
	master_volume = 1.0
	sfx_volume = 1.0
	muted = false

func to_dict() -> Dictionary:
	var out := {
		"hero": hero,
		"lance_skin": lance_skin,
		"optic_1x": optic_1x,
		"graphics_level": graphics_level,
		"graphics_schema": GRAPHICS_SCHEMA,
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
	}
	for spec in SLIDERS:
		var k: String = spec["key"]
		out[k] = get(k)
	return out

func from_dict(d: Dictionary) -> void:
	lance_skin = WeaponSkins.validate_lance(d.get("lance_skin"))
	optic_1x = WeaponSkins.validate_optic_1x(d.get("optic_1x"))
	var mv: Variant = d.get("master_volume")
	if (mv is float or mv is int) and is_finite(float(mv)):
		master_volume = clampf(float(mv), 0.0, 1.0)
	var sv: Variant = d.get("sfx_volume")
	if (sv is float or sv is int) and is_finite(float(sv)):
		sfx_volume = clampf(float(sv), 0.0, 1.0)
	var mt: Variant = d.get("muted")
	if mt is bool:
		muted = mt
	# JSON numbers load as floats. Unversioned saves include both 0..3 and 0..1.
	var schema: Variant = d.get("graphics_schema",0)
	var level: Variant = d.get("graphics_level")
	if (schema is int or schema is float) and schema>=0 and schema<=GRAPHICS_SCHEMA and float(schema)==floorf(float(schema)):
		if (level is int or level is float) and is_finite(float(level)) and float(level)==floorf(float(level)):
			graphics_level = 1 if level>=1 else 0
	if d.get("hero","") in preload("res://scripts/characters/roster.gd").NAMES:
		hero = d.hero
	for spec in SLIDERS:
		var k: String = spec["key"]
		if not d.has(k):
			continue
		if spec.get("bool",false):
			if d[k] is bool:
				set(k,d[k])
		elif (d[k] is float or d[k] is int) and is_finite(float(d[k])):
			set(k,clampf(d[k],spec.min,spec.max))
