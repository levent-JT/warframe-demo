class_name WorldBuilder
extends Node3D

# Thin orchestrator facade for the Gen-2 Clean Stylized Modern Arena (THE FINALS x Fortnite).
# Preserves the exact frozen WorldBuilder public API while delegating sky/lighting,
# clean 4-color architectural PBR materials, batched chamfered geometry, modern arena prefabs,
# supergraphic signage, layout, and zero-GC combat VFX to single-responsibility modules.

const Maps = preload("res://scripts/world/circuit_maps.gd")
var arena: Maps
var map_id := 0
var mats: Dictionary = {}
var zones: Array[Dictionary] = []

var _env_setup: EnvironmentSetup
var _mat_lib: PbrMaterialLibrary
var _batcher: MeshBatcher
var _prefabs: ArenaPrefabs
var _signs: SignageKit
var _arena_layout: ArenaLayout
var _vfx_pool: CombatVfxPool

func build_all(sign_font: Font = null, selected := 0) -> StandardMaterial3D:
	_env_setup = EnvironmentSetup.new()
	_env_setup.setup(self)

	_mat_lib = PbrMaterialLibrary.new()
	mats = _mat_lib.build_all()

	_batcher = MeshBatcher.new()
	_batcher.setup(self, mats)

	_prefabs = ArenaPrefabs.new()
	_prefabs.setup(_batcher)

	_signs = SignageKit.new()
	_signs.setup(_batcher, sign_font)

	map_id = selected
	if map_id == 0:
		_arena_layout = ArenaLayout.new()
		zones = _arena_layout.build(self, _batcher, _prefabs, _signs, sign_font)
	else:
		arena = Maps.new()
		arena.build(map_id,self,_batcher,_prefabs,sign_font,mats)

	_vfx_pool = CombatVfxPool.new()
	_vfx_pool.name = "CombatVfxPool"
	add_child(_vfx_pool)
	_vfx_pool.setup()

	return mats["steel"] as StandardMaterial3D

func get_zone_name(pos: Vector3) -> String:
	if map_id>0:
		if Maps.TAGS[map_id] == "MONDSTADT":
			var landmark: String = Maps.LAYOUTS["MONDSTADT"].get_landmark_name(pos)
			return "%02d   %s  /  蒙德城 · %s" % [map_id, Maps.TAGS[map_id], landmark]
		return "%02d   %s  /  %s" % [map_id,Maps.TAGS[map_id],Maps.NAMES[map_id]]
	for z in zones:
		if pos.x >= z["min_x"] and pos.x <= z["max_x"] and pos.z >= z["min_z"] and pos.z <= z["max_z"]:
			return z["name"]
	return "PROVING GROUND // 外围通道"

func spawn_tracer(start_pos: Vector3, end_pos: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_tracer(start_pos, end_pos)

func spawn_bullet_hole(point: Vector3, normal: Vector3, surface: String) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_bullet_hole(point, normal, surface)

func begin_discharge() -> void:
	if _vfx_pool: _vfx_pool.begin_discharge()

func accept_impact(point: Vector3, normal: Vector3) -> bool:
	return _vfx_pool != null and _vfx_pool.accept_impact(point,normal)

func spawn_sparks(point: Vector3, normal: Vector3, count: int = 6,
		col: Color = Color(1.0,0.68,0.22), surface: CombatVfxPool.Surface = CombatVfxPool.Surface.METAL) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_sparks(point,normal,count,col,surface)

func spawn_bullet_jump_ring(pos: Vector3, dir: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_bullet_jump_ring(pos, dir)

func spawn_double_jump_ring(pos: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_double_jump_ring(pos)

func spawn_roll_ring(pos: Vector3, dir: Vector3, kind: String) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_roll_ring(pos, dir, kind)

func spawn_slide_burst(pos: Vector3, dir: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_slide_burst(pos, dir)

func spawn_mantle_dust(point: Vector3, normal: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_mantle_dust(point, normal)

func spawn_melee_slash(pos: Vector3, basis: Basis, kind: String, color: Color) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_melee_slash(pos, basis, kind, color)

func spawn_wall_attack_burst(pos: Vector3, dir: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_wall_attack_burst(pos, dir)

func spawn_slam_shockwave(pos: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.spawn_slam_shockwave(pos)

func set_slam_preview(show_ring: bool, world_pos: Vector3) -> void:
	if _vfx_pool:
		_vfx_pool.set_slam_preview(show_ring, world_pos)
