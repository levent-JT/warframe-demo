extends TargetBot

const Runner = preload("res://scripts/characters/runner_rig.gd")
var rig := Runner.new()
var slot: int
var weapon_id: String
var target := -1
var decision := 0.0
var cooldown := 0.0
var recoil := 0.0
var motion := Vector3.ZERO
var facing := 0.0
var pitch := 0.0
var route: Array[Vector2i] = []
var path_time := 0.0
var corpse_time := 0.0
var _fade := 0.0
var _scatter := Vector3.ZERO
const DISSOLVE := 0.17
var shot_query := PhysicsRayQueryParameters3D.new()
var excluded: Array[RID] = []
var badge: Label3D
var tag: String

func deploy(number: int, title: String, font: Font, spawn: Vector3) -> void:
	slot = number
	tag = title
	weapon_id = ["carbine","kite","warden","smg","lance"][slot-1]
	_build_hitboxes({"body_y":1.12,"body_radius":0.25,"body_height":0.8,"head_y":1.61,
		"head_radius":0.16,"leg_radius":0.108,"leg_height":0.9,"stance_spread":0.125})
	_body_col.position.y = 1.12
	for child in get_children():
		if child is StaticBody3D:
			excluded.append(child.get_rid())
	shot_query.collision_mask = 7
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
	return_to(spawn)
	add_to_group("target_bots")

func return_to(at: Vector3) -> void:
	position = Vector3(at.x, maxf(0.0, at.y - 0.08), at.z)
	facing = atan2(at.x, at.z)
	target = -1
	route.clear()
	decision = 0.1*slot
	path_time = 0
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
	alive = true
	hp = max_hp
	shield = max_shield
	shield_delay = 0.0
	rig.visible = true
	_refresh_badge()
	badge.visible = true
	_set_collision_enabled(true)
	rig.pose(0.01,facing,0,motion,weapon_id,0)

func _refresh_badge() -> void:
	if badge == null:
		return
	if shield >= max_shield - 0.1 and hp >= max_hp - 0.1:
		badge.text = tag
	else:
		badge.text = "%s  %d|%d" % [tag, ceili(shield), ceili(hp)]

func tick_shield(dt: float) -> void:
	if not alive:
		return
	if shield_delay > 0.0:
		shield_delay = maxf(0.0, shield_delay - dt)
	elif shield < max_shield:
		shield = minf(max_shield, shield + ParkourConfig.SHIELD_REGEN_RATE * dt)
		_refresh_badge()

func on_kill_heal() -> void:
	if not alive:
		return
	hp = max_hp
	_refresh_badge()

func take_damage(amount: float, _dir: Vector3, _force: float = 5.0, _crit: bool = false,
		_point: Vector3 = Vector3.ZERO, source := 0) -> bool:
	if not alive or get_parent().winner>=0:
		return false
	shield_delay = ParkourConfig.SHIELD_REGEN_DELAY
	var remaining := amount
	if shield > 0.0:
		var absorbed := minf(shield, remaining)
		shield -= absorbed
		remaining -= absorbed
	if remaining > 0.0:
		hp = maxf(0.0, hp - remaining)
	_refresh_badge()
	if hp>0:
		return false
	alive = false
	_scatter = (_dir + Vector3.UP*0.32).normalized()
	_fade = DISSOLVE
	rig.weapon.visible = false
	get_parent().world.spawn_sparks(global_position+Vector3.UP*1.08,_scatter,18,Color(1.0,0.48,0.18),CombatVfxPool.Surface.ARMOR)
	badge.visible = false
	_set_collision_enabled(false)
	corpse_time = 3.0
	get_parent().record(source,slot)
	return true

# The round runs one simulation clock for all combatants.
func _process(dt: float) -> void:
	if _fade <= 0.0: return
	_fade = maxf(0.0,_fade-dt)
	var t := 1.0-_fade/DISSOLVE
	rig.position = _scatter*(0.30*t) - Vector3.UP*(0.14*t*t)
	rig.suit.transparency = smoothstep(0.0,0.96,t)
	if _fade <= 0.0: rig.visible = false
