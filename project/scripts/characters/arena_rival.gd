extends TargetBot

signal eliminated(victim_slot: int, killer_slot: int, death_pos: Vector3, scatter_dir: Vector3)

const Runner = preload("res://scripts/characters/runner_rig.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const ZONE_SOURCE := -1
const RIVAL_WEAPONS: Array[String] = ["m4", "wsp", "latron", "ak", "barrett"]
const HitRig = preload("res://scripts/characters/combat_hit_rig.gd")
var _hits := HitRig.new()
var rig := Runner.new()
var slot: int
var weapon_id: String
var match_locked: bool = false
var target := -1
var decision := 0.0
var cooldown := 0.0
var recoil := 0.0
var motion := Vector3.ZERO
var facing := 0.0
var pitch := 0.0
var route: Array[Vector2i] = []
var path_time := 0.0
var returning := false
var hop: TerraceHop
var hop_retry := 0.0
var corpse_time := 0.0
var _fade := 0.0
var _scatter := Vector3.ZERO
const DISSOLVE := 0.17
var shot_query := PhysicsRayQueryParameters3D.new()
var excluded: Array[RID] = []
var badge: Label3D
var tag: String
var _badge_shield: int = -1
var _badge_hp: int = -1

# The street grid connects separate terraces. Clear the higher lip before
# crossing it horizontally, then land on the ray-tested destination.
class TerraceHop:
	const HALF_G := 14.0
	var start: Vector3
	var end: Vector3
	var apex: float
	var crossing: float
	var clock: float
	var landing: float

	func _init(from: Vector3, to: Vector3, span: float) -> void:
		start = from
		end = to
		var lift := maxf(1.0, span * 0.48)
		apex = maxf(start.y, end.y) + lift
		crossing = sqrt((lift - 0.12) / HALF_G)
		clock = -sqrt((apex - start.y) / HALF_G)
		landing = sqrt((apex - end.y) / HALF_G)

	func point(time: float) -> Vector3:
		var pos := start.lerp(end, smoothstep(-crossing, crossing, time))
		pos.y = apex - HALF_G * time * time
		return pos

func deploy(number: int, title: String, font: Font, spawn: Vector3, yaw := INF) -> void:
	slot = number
	tag = title
	weapon_id = RIVAL_WEAPONS[(maxi(1, slot) - 1) % RIVAL_WEAPONS.size()]
	_hits.setup(self, false)
	_hits.reset(rig.hero)
	for child in get_children():
		if child is StaticBody3D:
			excluded.append(child.get_rid())
	shot_query.collision_mask = HitRig.AI_SHOT_MASK
	shot_query.exclude = excluded
	rig.setup(true)
	add_child(rig)
	badge = Label3D.new()
	badge.font = font
	badge.font_size = 32
	badge.pixel_size = 0.009
	badge.position.y = 2.04
	badge.outline_size = 7
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.modulate = Color("ffab76")
	badge.visibility_range_end = 32
	add_child(badge)
	return_to(spawn, yaw)
	add_to_group("target_bots")

func return_to(at: Vector3, yaw := INF) -> void:
	position = Vector3(at.x, maxf(0.0, at.y - 0.08), at.z)
	facing = yaw if is_finite(yaw) else atan2(at.x, at.z)
	target = -1
	route.clear()
	returning = false
	hop = null
	hop_retry = 0.0
	rig.air = 0.0
	decision = 0.1*slot
	path_time = 0.09 * slot
	motion = Vector3.ZERO
	cooldown = 0.85
	_fade = 0.0
	pitch = 0.0
	recoil = 0.0
	_scatter = Vector3.ZERO
	rig.position = Vector3.ZERO
	rig.suit.transparency = 0.0
	rig.weapon.visible = true
	rig.reset_motion()
	vitals.reset()
	_badge_shield = -1
	_badge_hp = -1
	rig.visible = true
	_refresh_badge()
	badge.visible = true
	_set_collision_enabled(true)
	sample_pose(0.01)

func get_aim_point() -> Vector3:
	return _hits.aim_point()

func _set_collision_enabled(enabled: bool) -> void:
	_hits.set_enabled(enabled)

func sample_pose(dt: float) -> void:
	rig.air = move_toward(rig.air, 1.0 if hop else 0.0, dt * 10.0)
	rig.pose(dt, facing, pitch, motion, weapon_id, recoil)
	rig.sync_hits(_hits)

func _refresh_badge() -> void:
	if badge == null:
		return
	var full := vitals.is_full()
	var s_int := -2 if full else ceili(vitals.shield)
	var h_int := -2 if full else ceili(vitals.hp)
	if s_int == _badge_shield and h_int == _badge_hp:
		return
	_badge_shield = s_int
	_badge_hp = h_int
	if full:
		badge.text = tag
	else:
		badge.text = "%s  %d|%d" % [tag, s_int, h_int]

func tick_vitals(dt: float, zone: Zone) -> void:
	var changed := vitals.tick_regen(dt)
	var before := vitals.hp
	if zone and zone.damage(vitals, position, dt):
		_eliminate(Vector3.ZERO, ZONE_SOURCE)
	elif changed or vitals.hp != before:
		_refresh_badge()

func on_kill_heal() -> void:
	if not vitals.alive:
		return
	vitals.heal_full_hp()
	_refresh_badge()

func take_damage(amount: float, _dir: Vector3, _force: float = 5.0, _crit: bool = false,
		_point: Vector3 = Vector3.ZERO, source := 0) -> bool:
	if not vitals.alive or match_locked:
		return false
	var res := vitals.apply_damage(amount)
	_refresh_badge()
	if not bool(res.killed):
		return false
	_eliminate(_dir, source)
	return true

func _eliminate(direction: Vector3, source: int) -> void:
	_scatter = (direction + Vector3.UP * 0.32).normalized()
	_fade = DISSOLVE
	rig.weapon.visible = false
	badge.visible = false
	_set_collision_enabled(false)
	corpse_time = 3.0
	eliminated.emit(slot, source, global_position + Vector3.UP * 1.08, _scatter)

# The round runs one simulation clock for all combatants.
func _process(dt: float) -> void:
	if _fade <= 0.0: return
	_fade = maxf(0.0,_fade-dt)
	var t := 1.0-_fade/DISSOLVE
	rig.position = _scatter*(0.30*t) - Vector3.UP*(0.14*t*t)
	rig.suit.transparency = smoothstep(0.0,0.96,t)
	if _fade <= 0.0: rig.visible = false
