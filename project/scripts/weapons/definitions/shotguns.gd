extends RefCounted

# Per-pellet damage. The cone is independent of the accuracy of its centre.
const ADS_SPREAD_RATIO := 0.20
const DOUBLE_HIP := 0.034
const SK12_HIP := 0.046

const DOUBLE := {
	"title": "725  双管霰弹枪",
	"slot_type": "primary",
	"geometry": "over_under",
	"mag": 2,
	"reload": 2.0,
	"fire_mode": "auto",
	"semi": false,
	"uncapped": true,
	"break_action": true,
	"rpm": 0.0,
	"damage": 10.0,
	"pellets": 10,
	"falloff_steps": [Vector2(30.0, 0.5), Vector2(50.0, 0.1)],
	"spread_hip": DOUBLE_HIP, "spread_ads": DOUBLE_HIP * ADS_SPREAD_RATIO,
	"hip_move_pen": 0.009, "hip_air_pen": 0.016, "hip_bloom": 0.010,
	"zoom_mult": 1.25, "ads_time": 0.16, "kick": 0.0034,
	"length": 0.62, "vm_sight": Vector3(0.0, 0.124, 0.020),
	"report": "double_shot", "pitch": 0.92,
}

const CAPACITY := 15
const PREPARE := 0.5
const INSERT := 0.3
const SK12 := {
	"title": "SK12  全自动霰弹枪",
	"slot_type": "primary",
	"geometry": "auto_shotgun",
	"mag": CAPACITY,
	"reload": PREPARE + CAPACITY * INSERT,
	"reload_start": PREPARE,
	"shell_time": INSERT,
	"fire_mode": "auto",
	"semi": false,
	"rpm": 360.0,
	"damage": 6.0,
	"pellets": 10,
	"falloff_start": 10.0,
	"falloff_end": 35.0,
	"falloff_min": 1.0 / 6.0,
	"spread_hip": SK12_HIP, "spread_ads": SK12_HIP * ADS_SPREAD_RATIO,
	"hip_move_pen": 0.012, "hip_air_pen": 0.019, "hip_bloom": 0.014,
	"zoom_mult": 1.20, "ads_time": 0.15, "kick": 0.0027,
	"length": 0.51, "vm_sight": Vector3(0.0, 0.156, 0.020),
	"report": "auto_shot", "pitch": 1.08,
}
