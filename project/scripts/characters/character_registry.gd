class_name CharacterRegistry
extends RefCounted

# Data-driven registry of target/playable anime characters (Gen-2: Keqing & Nahida).
# Future generations can register additional Genshin/anime characters via register_character()
# without touching combat orchestration, animation, FX, or HUD logic.

static var _specs: Dictionary = {}
static var _initialized: bool = false

static func _ensure_defaults() -> void:
	if _initialized:
		return
	_initialized = true
	_specs["keqing"] = {
		"kind": "keqing",
		"display_name": "KEQING",
		"element": "electro",
		"scene_path": "res://assets/genshin/keqing/keqing.glb",
		"shader_mode": "keqing_glb",
		"rig_path": "",
		"accent_color": Color(0.84, 0.22, 0.54),
		"bar_secondary_color": Color(0.58, 0.28, 0.96),
		"name_color": Color(0.98, 0.96, 1.0),
		"fx_primary": Color(0.76, 0.34, 1.0),
		"fx_secondary": Color(1.0, 0.84, 0.22),
		"fx_height": 1.62,
		"body_radius": 0.146,
		"body_height": 0.62,
		"body_y": 0.958,
		"leg_radius": 0.074,
		"leg_height": 0.812,
		"head_radius": 0.124,
		"head_y": 1.376,
		"head_z": 0.018,
		"pivot_y": 0.72,
		"bar_y": 1.76,
		"shadow_size": Vector2(0.88, 0.74),
		"stance_spread": 0.097,
	}
	_specs["nahida"] = {
		"kind": "nahida",
		"display_name": "NAHIDA",
		"element": "dendro",
		"scene_path": "res://scenes/nahida.tscn",
		"shader_mode": "nahida_fbx",
		"rig_path": "Model/Avatar_Loli_Catalyst_Nahida_Manekin/Skeleton3D",
		"accent_color": Color(0.18, 0.86, 0.48),
		"bar_secondary_color": Color(0.42, 0.95, 0.56),
		"name_color": Color(0.96, 1.0, 0.97),
		"fx_primary": Color(0.28, 0.96, 0.44),
		"fx_secondary": Color(1.0, 0.88, 0.26),
		"fx_height": 1.38,
		"body_radius": 0.119,
		"body_height": 0.50,
		"body_y": 0.788,
		"leg_radius": 0.066,
		"leg_height": 0.677,
		"head_radius": 0.132,
		"head_y": 1.153,
		"head_z": 0.016,
		"pivot_y": 0.64,
		"bar_y": 1.50,
		"shadow_size": Vector2(0.74, 0.62),
		"stance_spread": 0.075,
	}

	_specs["aha"] = {
		"kind": "aha",
		"display_name": "AEON AHA",
		"element": "quantum",
		"scene_path": "res://assets/hsr/aha/aha.glb",
		"shader_mode": "hsr_aha",
		"rig_path": "AhaModel/Skeleton3D",
		"accent_color": Color(0.95, 0.18, 0.34),
		"bar_secondary_color": Color(0.72, 0.34, 0.98),
		"name_color": Color(0.99, 0.96, 0.98),
		"fx_primary": Color(0.96, 0.22, 0.38),
		"fx_secondary": Color(0.78, 0.44, 1.0),
		"fx_height": 1.68,
		"body_radius": 0.144,
		"body_height": 0.64,
		"body_y": 0.99,
		"leg_radius": 0.072,
		"leg_height": 0.85,
		"head_radius": 0.124,
		"head_y": 1.48,
		"head_z": 0.012,
		"pivot_y": 0.74,
		"bar_y": 1.84,
		"shadow_size": Vector2(0.88, 0.74),
		"stance_spread": 0.095,
	}

static func get_spec(kind: String) -> Dictionary:
	_ensure_defaults()
	if _specs.has(kind):
		return _specs[kind]
	return _specs["keqing"]

static func register_character(kind: String, spec: Dictionary) -> void:
	_ensure_defaults()
	_specs[kind] = spec

static func list_kinds() -> PackedStringArray:
	_ensure_defaults()
	var out := PackedStringArray()
	for k: Variant in _specs.keys():
		out.append(str(k))
	return out
