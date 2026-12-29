extends RefCounted

# The first slot retains the free practice range. Slot 1 is the HD Mondstadt City open arena.
const NAMES := ["训练场", "蒙德城"]
const TAGS := ["RANGE", "MONDSTADT"]
const TIPS := [
	"自由跑酷 · 固定靶与移动靶 · 全武器试枪",
	"原神高清实景大地图 · 城墙蹬墙与高空子弹跳",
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

func build(id: int, parent: Node3D, batcher: MeshBatcher, prefabs: ArenaPrefabs, _font: Font, materials: Dictionary) -> void:
	index = clampi(id, 0, TAGS.size() - 1)
	b = batcher
	p = prefabs
	spawns.clear()
	for s: Vector3 in SPAWNS:
		spawns.append(s)

	b.partition_circuit = true
	CircuitTheme.apply(index, parent, materials)
	if TAGS[index] == "MONDSTADT":
		is_large_world = true
		var md = LAYOUTS["MONDSTADT"].new(b, p)
		var info: Dictionary = md.build_mondstadt(parent, grid)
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
