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
var ads_toggle: bool = false             # false = hold RMB (Warframe), true = toggle ADS
var base_fov: float = 74.0               # Vertical FOV: 74° ≈ 106.3° HFOV (CS2 16:9 native!)
var max_speed_fov_bonus: float = 14.0
var bullet_jump_fov_kick: float = 11.0
var auto_sprint: bool = false

# Gravity & Air
var gravity: float = 27.0
var aim_glide_gravity_scale: float = 0.16
var aim_glide_max_fall_speed: float = 2.6
var aim_glide_duration: float = 3.0
var air_control_accel: float = 24.0
var air_drag: float = 0.15

# Ground locomotion
var walk_speed: float = 6.9
var sprint_speed: float = 10.4
var crouch_speed: float = 4.6
var ground_accel: float = 72.0
var ground_friction: float = 11.8

# Slide (Alt)
var slide_boost_speed: float = 16.0
var slide_min_speed: float = 4.5
var slide_friction: float = 1.70
var slide_slope_accel: float = 28.0
var slide_boost_cooldown: float = 0.32

# Jumps & Bullet Jump (Alt + Space)
var jump_speed: float = 10.0
var double_jump_up_speed: float = 10.9
var double_jump_preserve_ratio: float = 0.96
var bullet_jump_speed: float = 20.8
var bullet_jump_momentum_inherit: float = 0.28
var bullet_jump_max_speed: float = 28.5
var bullet_jump_loft: float = 0.18

# Roll (Ctrl — instant 0ms latency ground & air!)
var roll_speed: float = 16.4
var roll_air_boost: float = 6.2
var roll_duration: float = 0.34
var roll_cooldown: float = 0.42

# Wall Hop & Wall Latch
var wall_hop_up_speed: float = 8.7
var wall_hop_climb_up_speed: float = 12.8
var wall_hop_forward_speed: float = 14.6
var wall_hop_push_out: float = 3.0
var wall_hop_interval: float = 0.25
var wall_latch_duration: float = 6.0

# Forgiveness & Feel
var coyote_time: float = 0.13
var input_buffer_time: float = 0.15
var crouch_jump_grace: float = 0.18
var hard_landing_velocity: float = 16.8
var hard_landing_duration: float = 0.45

const PRESETS := {
	"warframe": {
		"gravity": 27.0,
		"aim_glide_gravity_scale": 0.16,
		"aim_glide_duration": 3.0,
		"sprint_speed": 10.4,
		"slide_boost_speed": 16.0,
		"slide_friction": 1.70,
		"bullet_jump_speed": 20.8,
		"bullet_jump_max_speed": 28.5,
		"double_jump_up_speed": 10.9,
		"roll_speed": 16.4,
		"roll_air_boost": 6.2,
		"roll_cooldown": 0.42,
		"wall_hop_forward_speed": 14.6,
		"wall_hop_climb_up_speed": 12.8,
		"max_speed_fov_bonus": 14.0,
	},
	"hyper": {
		"gravity": 27.5,
		"aim_glide_gravity_scale": 0.15,
		"aim_glide_duration": 3.5,
		"sprint_speed": 12.2,
		"slide_boost_speed": 19.0,
		"slide_friction": 1.18,
		"bullet_jump_speed": 24.8,
		"bullet_jump_max_speed": 34.5,
		"double_jump_up_speed": 12.2,
		"roll_speed": 19.4,
		"roll_air_boost": 7.8,
		"roll_cooldown": 0.28,
		"wall_hop_forward_speed": 17.5,
		"wall_hop_climb_up_speed": 14.2,
		"max_speed_fov_bonus": 20.0,
	},
	"floaty": {
		"gravity": 21.5,
		"aim_glide_gravity_scale": 0.10,
		"aim_glide_duration": 4.8,
		"sprint_speed": 10.4,
		"slide_boost_speed": 16.2,
		"slide_friction": 1.55,
		"bullet_jump_speed": 22.0,
		"bullet_jump_max_speed": 29.5,
		"double_jump_up_speed": 12.4,
		"roll_speed": 16.8,
		"roll_air_boost": 6.6,
		"roll_cooldown": 0.38,
		"wall_hop_forward_speed": 15.2,
		"wall_hop_climb_up_speed": 14.0,
		"max_speed_fov_bonus": 14.0,
	},
}

const SLIDERS := [
	{"key": "cs_sensitivity", "label": "CS 标准灵敏度 (m_yaw 0.022°)", "group": "CS 瞄准与视角", "min": 0.15, "max": 6.0, "step": 0.05, "unit": ""},
	{"key": "cs_zoom_ratio", "label": "CS 开镜灵敏度倍率 (0.82=焦距等距)", "group": "CS 瞄准与视角", "min": 0.40, "max": 1.50, "step": 0.02, "unit": "x"},
	{"key": "base_fov", "label": "垂直 FOV (74° ≈ CS2 16:9 106°)", "group": "CS 瞄准与视角", "min": 65.0, "max": 100.0, "step": 1.0, "unit": "°"},
	{"key": "auto_sprint", "label": "自动冲刺 (开启后移动即冲刺)", "group": "CS 瞄准与视角", "bool": true},

	{"key": "bullet_jump_speed", "label": "子弹跳初速", "group": "子弹跳 & 二段跳", "min": 13.0, "max": 32.0, "step": 0.5, "unit": "m/s"},
	{"key": "bullet_jump_loft", "label": "平视子弹跳微仰角", "group": "子弹跳 & 二段跳", "min": 0.0, "max": 0.40, "step": 0.02, "unit": ""},
	{"key": "double_jump_up_speed", "label": "二段跳垂直推力", "group": "子弹跳 & 二段跳", "min": 7.0, "max": 16.0, "step": 0.2, "unit": "m/s"},
	{"key": "jump_speed", "label": "普通跳跃初速", "group": "子弹跳 & 二段跳", "min": 6.0, "max": 14.0, "step": 0.2, "unit": "m/s"},

	{"key": "slide_boost_speed", "label": "滑铲爆发初速", "group": "滑铲 & 翻滚", "min": 10.0, "max": 23.0, "step": 0.5, "unit": "m/s"},
	{"key": "slide_friction", "label": "滑铲地面摩擦 (越低越滑)", "group": "滑铲 & 翻滚", "min": 0.6, "max": 5.0, "step": 0.1, "unit": ""},
	{"key": "roll_speed", "label": "翻滚速度", "group": "滑铲 & 翻滚", "min": 10.0, "max": 24.0, "step": 0.5, "unit": "m/s"},
	{"key": "roll_air_boost", "label": "空中翻滚额外加速", "group": "滑铲 & 翻滚", "min": 2.0, "max": 12.0, "step": 0.2, "unit": "m/s"},
	{"key": "roll_cooldown", "label": "翻滚冷却", "group": "滑铲 & 翻滚", "min": 0.2, "max": 1.0, "step": 0.02, "unit": "s"},

	{"key": "wall_hop_forward_speed", "label": "蹬墙横跳速度", "group": "爬墙 & 滞空", "min": 8.0, "max": 22.0, "step": 0.5, "unit": "m/s"},
	{"key": "wall_hop_climb_up_speed", "label": "垂直爬墙蹬升速度", "group": "爬墙 & 滞空", "min": 8.0, "max": 18.0, "step": 0.2, "unit": "m/s"},
	{"key": "gravity", "label": "重力加速度", "group": "爬墙 & 滞空", "min": 15.0, "max": 38.0, "step": 0.5, "unit": "m/s²"},
	{"key": "aim_glide_gravity_scale", "label": "滑翔重力倍率", "group": "爬墙 & 滞空", "min": 0.05, "max": 0.40, "step": 0.01, "unit": ""},
	{"key": "aim_glide_duration", "label": "滑翔最大时长", "group": "爬墙 & 滞空", "min": 1.5, "max": 6.0, "step": 0.2, "unit": "s"},

	{"key": "coyote_time", "label": "土狼时间", "group": "手感容错", "min": 0.04, "max": 0.25, "step": 0.01, "unit": "s"},
	{"key": "input_buffer_time", "label": "按键预输入缓冲", "group": "手感容错", "min": 0.05, "max": 0.25, "step": 0.01, "unit": "s"},
	{"key": "sprint_speed", "label": "地面冲刺速度", "group": "手感容错", "min": 7.0, "max": 15.0, "step": 0.2, "unit": "m/s"},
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

func apply_preset(preset_name: String) -> void:
	if not PRESETS.has(preset_name):
		return
	var p: Dictionary = PRESETS[preset_name]
	for k in p.keys():
		set(k, p[k])

func reset_defaults() -> void:
	apply_preset("warframe")
	cs_sensitivity = 1.0
	cs_zoom_ratio = 1.0
	base_fov = 74.0
	auto_sprint = false
	aim_glide_max_fall_speed = 2.6
	air_control_accel = 24.0
	air_drag = 0.15
	walk_speed = 6.9
	crouch_speed = 4.6
	ground_accel = 72.0
	ground_friction = 11.8
	slide_min_speed = 4.5
	slide_slope_accel = 28.0
	slide_boost_cooldown = 0.32
	jump_speed = 10.0
	double_jump_preserve_ratio = 0.96
	bullet_jump_momentum_inherit = 0.28
	bullet_jump_loft = 0.18
	roll_duration = 0.34
	wall_hop_up_speed = 8.7
	wall_hop_push_out = 3.0
	wall_hop_interval = 0.25
	wall_latch_duration = 6.0
	coyote_time = 0.13
	input_buffer_time = 0.15
	crouch_jump_grace = 0.18
	hard_landing_velocity = 16.8
	hard_landing_duration = 0.45
	bullet_jump_fov_kick = 11.0

func to_dict() -> Dictionary:
	var out := {}
	for spec in SLIDERS:
		var k: String = spec["key"]
		out[k] = get(k)
	return out

func from_dict(d: Dictionary) -> void:
	for spec in SLIDERS:
		var k: String = spec["key"]
		if d.has(k):
			set(k, d[k])
