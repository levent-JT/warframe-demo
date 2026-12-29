extends RefCounted

# The first slot retains the free practice range. The other slots are six-way arenas.
const NAMES := ["训练场","日冕环站","双轨货港","潮汐泵房","悬空回廊","霜脊阵列","风洞列车","熔炉工坊","折光庭院","引力天井","零点中枢","蒙德城"]
const TAGS := ["RANGE","CORONA","FREIGHT","TIDE","OVERPASS","FROST","TUNNEL","KILN","PRISM","ORBIT","NEXUS","MONDSTADT"]
const TIPS := ["自由跑酷 · 固定靶与移动靶","中环交火 · 两侧高台","集装箱巷战 · 双轨穿插","四座泵塔 · 跨越水渠","双层十字桥 · 桥下反击","错落冰脊 · 连续蹬墙","三线长廊 · 侧翼包抄","中央熔炉 · 近战绕后","折角掩体 · 中庭狙击","螺旋跳台 · 抢占制高点","多层据点 · 双向突入","原神实景大地图 · 城墙蹬墙与高空子弹跳"]
const CircuitTheme = preload("res://scripts/world/circuit_theme.gd")
const COLORS = CircuitTheme.COLORS
const ZENITHS = CircuitTheme.ZENITHS
const SKIES = CircuitTheme.SKIES
const HORIZONS = CircuitTheme.HORIZONS
const SPAWNS := [Vector3(0,0.08,28),Vector3(26,0.08,17),Vector3(26,0.08,-17),
	Vector3(0,0.08,-28),Vector3(-26,0.08,-17),Vector3(-26,0.08,17)]
const BOTH := [-1.0,1.0]
var b: MeshBatcher
var p: ArenaPrefabs
var index: int
var grid := AStarGrid2D.new()
var spawns: Array[Vector3] = []
var nav_origin := Vector2.ZERO
var nav_cell_size := 1.0
var nav_bounds := Rect2(-32.0, -32.0, 64.0, 64.0)
var has_elevation := false
var is_large_world := false
var engage_range := 31.0
var shot_range := 68.0
var spawn_yaw := 0.0

const Stadium = preload("res://scripts/world/maps/circuit_stadium.gd")
const Navigation = preload("res://scripts/world/maps/circuit_navigation.gd")
const LayoutBase = preload("res://scripts/world/maps/circuit_layout_base.gd")
const LAYOUTS := {
	"CORONA": preload("res://scripts/world/maps/corona.gd"),
	"FREIGHT": preload("res://scripts/world/maps/freight.gd"),
	"TIDE": preload("res://scripts/world/maps/tide.gd"),
	"OVERPASS": preload("res://scripts/world/maps/overpass.gd"),
	"FROST": preload("res://scripts/world/maps/frost.gd"),
	"TUNNEL": preload("res://scripts/world/maps/tunnel.gd"),
	"KILN": preload("res://scripts/world/maps/kiln.gd"),
	"PRISM": preload("res://scripts/world/maps/prism.gd"),
	"ORBIT": preload("res://scripts/world/maps/orbit.gd"),
	"NEXUS": preload("res://scripts/world/maps/nexus.gd"),
	"MONDSTADT": preload("res://scripts/world/maps/mondstadt.gd"),
}

func build(id: int, parent: Node3D, batcher: MeshBatcher, prefabs: ArenaPrefabs, font: Font, materials: Dictionary) -> void:
	index = id
	b = batcher
	p = prefabs
	spawns.clear()
	for s: Vector3 in SPAWNS:
		spawns.append(s)
	nav_origin = Vector2.ZERO
	nav_cell_size = 1.0
	nav_bounds = Rect2(-32.0, -32.0, 64.0, 64.0)
	has_elevation = false
	is_large_world = false
	engage_range = 31.0
	shot_range = 68.0
	spawn_yaw = 0.0

	b.partition_circuit = true
	CircuitTheme.apply(index,parent,materials)
	if TAGS[index] == "MONDSTADT":
		is_large_world = true
		var md = LAYOUTS["MONDSTADT"].new(b,p)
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
	Stadium.new(b,p).build_stadium(font,index,TAGS[index],SPAWNS)
	if index != 0:
		var layout: LayoutBase = LAYOUTS[TAGS[index]].new(b,p)
		layout.build_layout()
	if index in [7,9,10]:
		CircuitTheme.add_night_lights(index,b.detail_root)
	b.flush()
	Navigation.build(grid,b.navigation_bounds)
