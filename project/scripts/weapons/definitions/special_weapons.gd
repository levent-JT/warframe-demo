extends RefCounted

const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")

const WARDEN := {"title":"守望  精确步枪", "mag":14, "reload":1.48, "damage":54, "hs_mult":2.00, "zoom":24,
	"rpm":285, "semi":true, "kick":0.015, "length":0.57, "report":"rifle_shot", "pitch":0.82,
	"fire_mode":"semi", "pellets":1, "pattern":"spray",
	"spread_hip":0.032, "spread_ads":0.0005, "hip_move_pen":0.022, "hip_air_pen":0.030, "hip_bloom":0.024,
	"falloff_start":36.0, "falloff_end":72.0, "falloff_min":0.72,
	"geometry":"warden", "default_skin":""}
const CHIME := {"title":"暮钟  重手枪", "mag":1, "reload":0.95, "damage":92, "hs_mult":2.20, "zoom":18,
	"rpm":150, "semi":true, "kick":0.024, "length":0.17, "report":"shotgun_shot", "pitch":1.25,
	"fire_mode":"semi", "pellets":1, "pattern":"spray",
	"spread_hip":0.021, "spread_ads":0.0006, "hip_move_pen":0.015, "hip_air_pen":0.022, "hip_bloom":0.016,
	"falloff_start":20.0, "falloff_end":46.0, "falloff_min":0.55,
	"geometry":"chime", "default_skin":""}
const LANCE := {"title":"极光  狙击枪", "mag":5, "reload":2.05, "damage":120, "hs_mult":2.35, "zoom":50,
	"rpm":56, "semi":true, "kick":0.042, "length":0.79, "report":"shotgun_shot", "pitch":0.77,
	"fire_mode":"semi", "pellets":1, "pattern":"scope",
	"spread_hip":0.068, "spread_ads":0.0, "hip_move_pen":0.035, "hip_air_pen":0.048, "hip_bloom":0.030,
	"falloff_start":55.0, "falloff_end":110.0, "falloff_min":0.85,
	"geometry":"lance", "default_skin":Skins.DEFAULT_LANCE}
const KITE := {"title":"游隼  全自动冲锋枪", "mag":44, "reload":1.28, "damage":16, "hs_mult":1.70, "zoom":7,
	"rpm":1100, "semi":false, "kick":0.0024, "length":0.255, "report":"smg_shot", "pitch":1.24,
	"fire_mode":"auto", "pellets":1, "pattern":"spray",
	"spread_hip":0.019, "spread_ads":0.0014, "hip_move_pen":0.011, "hip_air_pen":0.016, "hip_bloom":0.024,
	"falloff_start":11.0, "falloff_end":28.0, "falloff_min":0.45,
	"geometry":"kite", "default_skin":""}
const TRIAD := {"title":"鸣弦  三连发步枪", "mag":27, "reload":1.50, "damage":33, "hs_mult":1.85, "zoom":21,
	"rpm":1080, "burst":3, "pause":0.24, "semi":true, "kick":0.0052, "length":0.51, "report":"rifle_shot", "pitch":1.16,
	"fire_mode":"burst", "pellets":1, "pattern":"spray",
	"spread_hip":0.027, "spread_ads":0.0008, "hip_move_pen":0.019, "hip_air_pen":0.026, "hip_bloom":0.024,
	"falloff_start":28.0, "falloff_end":58.0, "falloff_min":0.68,
	"geometry":"triad", "default_skin":""}
const BREACH := {"title":"破晓  双管霰弹枪", "mag":2, "reload":1.32, "damage":24, "hs_mult":1.45, "zoom":8,
	"rpm":270, "semi":true, "kick":0.030, "length":0.42, "report":"shotgun_shot", "pitch":0.88,
	"fire_mode":"semi", "pellets":9, "pattern":"disk",
	"spread_hip":0.056, "spread_ads":0.034, "hip_move_pen":0.014, "hip_air_pen":0.020, "hip_bloom":0.018,
	"falloff_start":7.0, "falloff_end":20.0, "falloff_min":0.25,
	"geometry":"breach", "default_skin":""}
const CYCLONE := {"title":"涡轮  加速机枪", "mag":64, "reload":2.75, "damage":20, "hs_mult":1.70, "zoom":13,
	"rpm":420, "peak_rpm":920, "semi":false, "kick":0.0044, "length":0.66, "report":"rifle_shot", "pitch":0.79,
	"fire_mode":"auto", "pellets":1, "pattern":"spray",
	"spread_hip":0.034, "spread_ads":0.0016, "hip_move_pen":0.024, "hip_air_pen":0.032, "hip_bloom":0.034,
	"falloff_start":22.0, "falloff_end":48.0, "falloff_min":0.58,
	"geometry":"cyclone", "default_skin":""}
const LOOM := {"title":"裂帛  五针弩", "mag":6, "reload":1.72, "damage":26, "hs_mult":1.85, "zoom":27,
	"rpm":112, "semi":true, "kick":0.015, "length":0.54, "report":"smg_shot", "pitch":0.70,
	"fire_mode":"semi", "pellets":5, "pattern":"fan",
	"spread_hip":0.038, "spread_ads":0.003, "hip_move_pen":0.016, "hip_air_pen":0.022, "hip_bloom":0.014,
	"falloff_start":26.0, "falloff_end":54.0, "falloff_min":0.60,
	"geometry":"loom", "default_skin":""}
