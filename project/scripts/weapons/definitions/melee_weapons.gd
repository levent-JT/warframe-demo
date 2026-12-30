extends RefCounted

# Extensible Single-Source-of-Truth Registry for Melee Weapons + Gun-Butt Fallback.
# Secondary loadout slot chooses between Pistols (deagle/furis/glock -> E uses Gun-Butt melee)
# and Melee Weapons (long_dagger & future blades -> E and slot 2 use the equipped melee weapon).

const DEFAULT_MELEE := "long_dagger"
const GUN_BUTT_ID := "gun_butt"
const MELEE_ORDER: Array[String] = [
	"long_dagger",
]

const MELEE_STATS := {
	"long_dagger": {
		"title": "长匕首  战术长刃",
		"short_name": "长匕首",
		"category": "dagger",
		"is_gun_butt": false,
		"geometry": "long_dagger",
		"tip_offset": Vector3(0.0, -0.018, -0.560),
		"damage_1": 55.0,
		"damage_2": 65.0,
		"damage_3": 95.0,
		"damage_spin": 95.0,
		"damage_air": 70.0,
		"damage_wall": 115.0,
		"damage_slam": 135.0,
		"dur_1": 0.21,
		"dur_2": 0.21,
		"dur_3": 0.27,
		"dur_spin": 0.30,
		"dur_air": 0.24,
		"dur_wall": 0.34,
		"dur_slam_windup": 0.065,
		"dur_slam_recovery": 0.30,
		"combo_gate": 0.44,
		"reach": 3.25,
		"reach_spin": 3.85,
		"reach_air": 3.45,
		"reach_wall": 4.25,
		"slam_radius_min": 5.4,
		"slam_radius_max": 6.8,
		"lunge_1": 4.6,
		"lunge_2": 4.8,
		"lunge_3": 7.2,
		"spin_speed": 15.8,
		"air_lunge": 9.4,
		"air_lift_scale": 1.0,
		"air_vel_blend": 0.82,
		"wall_speed": 21.5,
		"slam_dive_speed": 36.0,
		"slam_min_vy": -26.0,
		"slash_scale": 1.0,
		"slash_color": Color(0.20, 0.90, 1.0),
		"heavy_color": Color(1.0, 0.78, 0.16),
		"vm_scale": 0.84,
		"vm_offset": Vector3(0.0, 0.0, -0.02),
		"vm_idle_pos": Vector3(0.30, -0.34, -0.44),
		"vm_idle_rot": Vector3(0.32, 0.24, 0.42),
	},
}

# Gun-Butt Melee (used automatically whenever Secondary slot is a Pistol instead of a Melee weapon):
# Fixed 50 damage, 0.5x reach/radius, 2.0x swing & recovery stiffness, sharply reduced aerial displacement!
const GUN_BUTT_STATS := {
	"title": "枪托近战  武器砸击",
	"short_name": "枪托",
	"category": "gun_butt",
	"is_gun_butt": true,
	"geometry": "",
	"tip_offset": Vector3(0.0, 0.0, -0.45),
	"damage_1": 50.0,
	"damage_2": 50.0,
	"damage_3": 50.0,
	"damage_spin": 50.0,
	"damage_air": 50.0,
	"damage_wall": 50.0,
	"damage_slam": 50.0,
	"dur_1": 0.42,
	"dur_2": 0.42,
	"dur_3": 0.54,
	"dur_spin": 0.60,
	"dur_air": 0.48,
	"dur_wall": 0.68,
	"dur_slam_windup": 0.130,
	"dur_slam_recovery": 0.60,
	"combo_gate": 0.72,
	"reach": 1.625,
	"reach_spin": 1.925,
	"reach_air": 1.725,
	"reach_wall": 2.125,
	"slam_radius_min": 2.7,
	"slam_radius_max": 3.4,
	"lunge_1": 2.2,
	"lunge_2": 2.4,
	"lunge_3": 3.2,
	"spin_speed": 11.2,
	"air_lunge": 4.2,
	"air_lift_scale": 0.42,
	"air_vel_blend": 0.52,
	"wall_speed": 12.2,
	"slam_dive_speed": 28.0,
	"slam_min_vy": -21.0,
	"slash_scale": 0.52,
	"slash_color": Color(0.95, 0.88, 0.76),
	"heavy_color": Color(1.0, 0.66, 0.28),
	"vm_scale": 1.0,
	"vm_offset": Vector3.ZERO,
	"vm_idle_pos": Vector3.ZERO,
	"vm_idle_rot": Vector3.ZERO,
}

static func is_melee_weapon(id: Variant) -> bool:
	return id is String and MELEE_STATS.has(id)

static func is_gun_butt(id: Variant) -> bool:
	return id is String and id == GUN_BUTT_ID

static func validate(id: Variant) -> String:
	if id is String:
		if id == GUN_BUTT_ID:
			return GUN_BUTT_ID
		if MELEE_STATS.has(id):
			return id
	return GUN_BUTT_ID

static func get_stats(id: String) -> Dictionary:
	if id == GUN_BUTT_ID:
		return GUN_BUTT_STATS
	return MELEE_STATS.get(id, GUN_BUTT_STATS)
