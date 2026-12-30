extends RefCounted

# Extensible Single-Source-of-Truth Registry for Melee Weapons.
# Add future melee classes (katana, heavy_blade, dual_swords, polearm, tonfa, gunblade)
# here with zero scattered ID checks across combat, rig, viewmodel, or UI.

const DEFAULT_MELEE := "long_dagger"
const MELEE_ORDER: Array[String] = [
	"long_dagger",
]

const MELEE_STATS := {
	"long_dagger": {
		"title": "长匕首  战术长刃",
		"short_name": "长匕首",
		"category": "dagger",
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
		"wall_speed": 21.5,
		"slash_color": Color(0.20, 0.90, 1.0),
		"heavy_color": Color(1.0, 0.78, 0.16),
		"vm_scale": 0.84,
		"vm_offset": Vector3(0.0, 0.0, -0.02),
		"vm_idle_pos": Vector3(0.30, -0.34, -0.44),
		"vm_idle_rot": Vector3(0.32, 0.24, 0.42),
	},
}

static func validate(id: Variant) -> String:
	if id is String and MELEE_STATS.has(id):
		return id
	return DEFAULT_MELEE

static func get_stats(id: String) -> Dictionary:
	return MELEE_STATS.get(id, MELEE_STATS[DEFAULT_MELEE])
