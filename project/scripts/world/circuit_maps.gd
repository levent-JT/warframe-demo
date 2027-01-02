extends RefCounted

# Single-Source-of-Truth Map Registry.
# Adding a new arena map requires registering one MapSpec entry here + its layout script.
const MAP_SPECS: Array[Dictionary] = [
	{
		"id": 0,
		"tag": "RANGE",
		"name": "训练场",
		"menu_label": "00     自由训练场 (靶场)     /     全武器试枪与跑酷",
		"tip": "自由跑酷 · 固定靶与移动靶 · 全武器试枪",
		"mode": "training",
		"theme": "range",
		"has_match": false,
		"restrict_loadout": false,
		"default_spawn": Vector3(0.0, 0.08, 16.0),
		"layout_key": "",
		"menu_height": 50,
		"menu_font": 15,
	},
	{
		"id": 1,
		"tag": "MONDSTADT",
		"name": "蒙德城",
		"menu_label": "01     蒙德城     /     原神高清实景大地图 (1 人 + 5 AI)",
		"tip": "移动安全区 · 圈外每秒扣 10 生命，无视护盾",
		"mode": "arena",
		"theme": "mondstadt",
		"has_match": true,
		"restrict_loadout": true,
		"default_spawn": Vector3(0.0, 0.05, 104.0),
		"layout_key": "MONDSTADT",
		"wind_chant": true,
		"safe_zone": true,
		"menu_height": 56,
		"menu_font": 16,
	},
]

const NAMES := ["训练场", "蒙德城"]
const TAGS := ["RANGE", "MONDSTADT"]
const TIPS := [
	"自由跑酷 · 固定靶与移动靶 · 全武器试枪",
	"移动安全区 · 圈外每秒扣 10 生命，无视护盾",
]
const CircuitTheme = preload("res://scripts/world/circuit_theme.gd")
const COLORS = CircuitTheme.COLORS
const ZENITHS = CircuitTheme.ZENITHS
const SKIES = CircuitTheme.SKIES
const HORIZONS = CircuitTheme.HORIZONS
const SPAWNS := [
	Vector3(0.0, 0.05, 104.0),
	Vector3(0.0, 3.89, 72.0),
	Vector3(24.0, 6.58, 52.0),
	Vector3(-30.0, 12.90, 42.0),
	Vector3(4.0, 12.90, 20.0),
	Vector3(-32.0, 16.66, 14.0),
	Vector3(0.0, 25.60, -12.0),
	Vector3(0.0, 29.77, -62.0),
]
const BOTH := [-1.0, 1.0]
var b: MeshBatcher
var p: ArenaPrefabs
var index: int
var grid := AStarGrid2D.new()
var spawns: Array[Vector3] = []
var nav_origin := Vector2.ZERO
var nav_cell_size := 2.5
var nav_bounds := Rect2(-90.0, -120.0, 180.0, 230.0)
var has_elevation := true
var is_large_world := true
var engage_range := 68.0
var shot_range := 145.0
var spawn_yaw := -0.42

const LAYOUTS := {
	"MONDSTADT": preload("res://scripts/world/maps/mondstadt.gd"),
}

static func get_spec(id: int) -> Dictionary:
	return MAP_SPECS[clampi(id, 0, MAP_SPECS.size() - 1)]

static func is_arena(id: int) -> bool:
	return bool(get_spec(id).get("has_match", false))

static func restricts_loadout(id: int) -> bool:
	return bool(get_spec(id).get("restrict_loadout", false))

static func get_landmark_label(id: int, pos: Vector3) -> String:
	var spec := get_spec(id)
	var key := String(spec.get("layout_key", ""))
	if key != "" and LAYOUTS.has(key) and LAYOUTS[key].has_method("get_landmark_name"):
		return String(LAYOUTS[key].get_landmark_name(pos))
	return ""

func build(id: int, parent: Node3D, batcher: MeshBatcher, prefabs: ArenaPrefabs, _font: Font, materials: Dictionary) -> void:
	index = clampi(id, 0, MAP_SPECS.size() - 1)
	var spec := get_spec(index)
	b = batcher
	p = prefabs
	spawns.clear()
	for s: Vector3 in SPAWNS:
		spawns.append(s)

	b.partition_circuit = true
	CircuitTheme.apply(index, parent, materials, String(spec.get("theme", "range")))
	var layout_key := String(spec.get("layout_key", ""))
	if layout_key != "" and LAYOUTS.has(layout_key):
		is_large_world = true
		var builder = LAYOUTS[layout_key].new(b, p)
		var info: Dictionary = builder.build_mondstadt(parent, grid)
		spawns = info.get("spawns", spawns)
		nav_origin = info.get("nav_origin", nav_origin)
		nav_cell_size = float(info.get("nav_cell_size", 2.5))
		nav_bounds = info.get("nav_bounds", nav_bounds)
		has_elevation = bool(info.get("has_elevation", true))
		engage_range = float(info.get("engage_range", 68.0))
		shot_range = float(info.get("shot_range", 145.0))
		spawn_yaw = float(info.get("spawn_yaw", -0.42))
		b.flush()
		return
	b.flush()
