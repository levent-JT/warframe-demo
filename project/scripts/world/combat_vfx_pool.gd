class_name CombatVfxPool
extends Node3D

enum Surface { CONCRETE, METAL, ARMOR }

# 100% Pre-Allocated Zero-GC 3D Combat VFX Pools (Tracers, Bullet Holes, Impact Flashes,
# Ballistic Sparks, Parkour Shockwaves) — tuned for crisp visibility in BOTH daylight & night maps.

const ActiveSlots = preload("res://scripts/core/active_slots.gd")
const Assets = preload("res://scripts/world/combat_vfx_assets.gd")
const TRACER_SHADER = Assets.TRACER_SHADER
const MobilityAssets = preload("res://scripts/world/vfx/mobility_vfx_assets.gd")

var _impacts := preload("res://scripts/world/vfx/impact_effects.gd").new()
var _tracers := preload("res://scripts/world/vfx/tracer_effects.gd").new()
var _mobility := preload("res://scripts/world/vfx/mobility_effects.gd").new()

func setup() -> void:
	Assets.ensure()
	MobilityAssets.ensure()
	_impacts.setup(self)
	_tracers.setup(self)
	_mobility.setup(self)

func set_slam_preview(show_ring: bool, world_pos: Vector3) -> void:
	_mobility.set_slam_preview(show_ring, world_pos)

func spawn_bullet_hole(point: Vector3, normal: Vector3, _surface: String) -> void:
	_impacts.spawn_bullet_hole(point, normal, _surface)

func spawn_tracer(start_pos: Vector3, end_pos: Vector3, tint: Color = Color(1.0, 1.0, 1.0, 0.0)) -> void:
	_tracers.spawn_tracer(start_pos, end_pos, tint)

func begin_discharge() -> void:
	_impacts.begin_discharge()

func accept_impact(point: Vector3, normal: Vector3) -> bool:
	return _impacts.accept_impact(point, normal)

func spawn_sparks(point: Vector3, normal: Vector3, count: int = 6, _col: Color = Color(0.99,0.78,0.14), surface: Surface = Surface.METAL) -> void:
	_impacts.spawn_sparks(point, normal, count, surface == Surface.ARMOR, surface == Surface.METAL)

func spawn_bullet_jump_ring(pos: Vector3, dir: Vector3) -> void:
	_mobility.spawn_bullet_jump_ring(pos, dir)

func spawn_double_jump_ring(pos: Vector3) -> void:
	_mobility.spawn_ring(pos + Vector3(0.0, 0.12, 0.0), Vector3.UP, false, 0.24, 1.85)

func spawn_roll_ring(pos: Vector3, dir: Vector3, kind: String) -> void:
	var axis := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var is_gold := kind == "GLIDE_ROLL" or kind == "BACKFLIP"
	_mobility.spawn_ring(pos + Vector3(0.0, 0.78, 0.0) - axis * 0.18, axis, is_gold, 0.22, 1.55)
	if kind == "GLIDE_ROLL":
		spawn_sparks(pos + Vector3(0.0, 0.75, 0.0), -axis, 5, Color(0.20, 0.85, 1.0), Surface.ARMOR)

func spawn_slide_burst(pos: Vector3, dir: Vector3) -> void:
	var back := -dir.normalized() if dir.length_squared() > 0.0001 else Vector3.BACK
	spawn_sparks(pos + Vector3(0.0, 0.08, 0.0), (back + Vector3.UP * 0.45).normalized(), 5, Color(1.0, 0.82, 0.30), Surface.METAL)

func spawn_mantle_dust(point: Vector3, normal: Vector3) -> void:
	spawn_sparks(point + Vector3(0.0, 0.04, 0.0), normal, 5, Color(0.88, 0.92, 0.98), Surface.CONCRETE)

func spawn_slam_shockwave(pos: Vector3) -> void:
	_mobility.spawn_ring(pos + Vector3(0.0, 0.12, 0.0), Vector3.UP, true, 0.40, 6.6)
	spawn_sparks(pos + Vector3(0.0, 0.2, 0.0), Vector3.UP, 14, Color(0.99, 0.78, 0.14))

func spawn_melee_slash(pos: Vector3, basis: Basis, kind: String, color: Color, slash_scale: float = 1.0, slash_alpha: float = 0.92) -> void:
	_mobility.spawn_melee_slash(pos, basis, kind, color, slash_scale, slash_alpha)

func spawn_wall_attack_burst(pos: Vector3, dir: Vector3) -> void:
	var axis := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	_mobility.spawn_ring(pos + Vector3(0.0, 0.92, 0.0) - axis * 0.16, axis, false, 0.26, 1.95)
	spawn_sparks(pos + Vector3(0.0, 0.92, 0.0), axis, 9, Color(1.0, 0.82, 0.22), Surface.ARMOR)

func _process(dt: float) -> void:
	_impacts.advance(dt)
	_tracers.advance(dt)
	_mobility.advance(dt)
