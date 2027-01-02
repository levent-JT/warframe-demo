extends RefCounted

const Layout = preload("res://scripts/world/maps/duel_layout.gd")
const Art = preload("res://scripts/world/maps/duel_art.gd")
const NAV_ORIGIN := Vector2.ONE - Layout.HALF

var b: MeshBatcher
var p: ArenaPrefabs

func _init(batcher: MeshBatcher, prefabs: ArenaPrefabs) -> void:
	b = batcher
	p = prefabs

func build(parent: Node3D, grid: AStarGrid2D, font: Font, mats: Dictionary) -> Dictionary:
	var geometry := Layout.blocks()
	Layout.add_collision(b.col_root, b, geometry)
	for block in geometry:
		if block.kind == "floor":
			b.add_box(block.center, block.size, block.mat, false)
		else:
			b.add_chamfered_box(block.center, block.size, 0.055, block.mat, false)
	Art.decorate(parent, b, p, font, mats, geometry)
	_build_navigation(grid, geometry)
	return {
		"spawns": Layout.SPAWNS.duplicate(),
		"nav_origin": NAV_ORIGIN,
		"nav_cell_size": 1.0,
		"nav_bounds": Rect2(NAV_ORIGIN - Vector2.ONE * 0.5, Vector2(grid.region.size)),
		"has_elevation": false,
		"is_large_world": false,
		"engage_range": 65.0,
		"shot_range": 110.0,
		"spawn_yaw": Layout.spawn_yaw(Layout.SPAWNS[0]),
	}

static func _build_navigation(grid: AStarGrid2D, geometry: Array[Dictionary]) -> void:
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(Layout.HALF * 2.0) - Vector2i.ONE)
	grid.cell_size = Vector2.ONE
	grid.offset = NAV_ORIGIN
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for block in geometry:
		if block.kind == "floor" or block.kind == "rim":
			continue
		# The AI rounds the position to the nearest metre when testing a
		# step. Leave half a cell in addition to the actor's radius.
		var bounds := Layout.footprint(block).grow(0.5 + ParkourMovement.PLAYER_RADIUS)
		var first := Vector2i((bounds.position - NAV_ORIGIN).ceil())
		var last := Vector2i((bounds.end - NAV_ORIGIN).floor())
		var cells := Rect2i(first, last - first + Vector2i.ONE)
		grid.fill_solid_region(cells.intersection(grid.region))

static func get_landmark_name(pos: Vector3) -> String:
	if absf(pos.z) > 28.0:
		return "蓝区" if pos.z > 0.0 else "橙区"
	if absf(pos.x) >= 19.0:
		return "东侧长廊" if pos.x > 0.0 else "西侧长廊"
	if absf(pos.z) <= 7.0:
		return "中央闸口"
	return "蓝区前场" if pos.z > 0.0 else "橙区前场"
