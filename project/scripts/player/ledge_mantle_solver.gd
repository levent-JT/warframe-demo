extends RefCounted

# Warframe-style non-locking automatic ledge grab & vault (Mantle).
# Smoothly lifts the player onto waist-to-head-high ledges while preserving forward
# flow, refreshing air resources, and allowing instant jump / slide / roll cancel.

signal mantle_fx(point: Vector3, normal: Vector3)

const MIN_LEDGE_HEIGHT := 0.52
const MAX_LEDGE_HEIGHT := 2.08
const PROBE_DEPTH := 0.56
const MANTLE_COOLDOWN := 0.22
const PROBE_HEIGHTS := [1.15, 0.72, 1.58, 0.30]

var _body: CharacterBody3D
var _config: ParkourConfig
var _audio: TacticalAudio
var _cam_rig: PlayerCameraRig
var _forward_ray := PhysicsRayQueryParameters3D.new()
var _down_ray := PhysicsRayQueryParameters3D.new()
var _stand_query := PhysicsShapeQueryParameters3D.new()

var active := false
var progress := 0.0
var duration := 0.20
var cooldown := 0.0
var queued_roll := false
var queued_roll_dir := Vector3.ZERO
var start_pos := Vector3.ZERO
var target_pos := Vector3.ZERO
var ledge_point := Vector3.ZERO
var ledge_normal := Vector3.FORWARD
var exit_velocity := Vector3.ZERO
var _wind_offset := Vector3.ZERO
var _max_horizontal_speed := 0.0

func setup(body: CharacterBody3D, cfg: ParkourConfig, sfx: TacticalAudio, cam_rig: PlayerCameraRig) -> void:
	_body = body
	_config = cfg
	_audio = sfx
	_cam_rig = cam_rig

	var exclude: Array[RID] = [body.get_rid()]
	_forward_ray.collision_mask = 1
	_forward_ray.exclude = exclude
	_down_ray.collision_mask = 1
	_down_ray.exclude = exclude

	var shape := CapsuleShape3D.new()
	shape.radius = ParkourMovement.PLAYER_RADIUS * 0.94
	shape.height = ParkourMovement.STAND_HEIGHT - 0.08
	_stand_query.shape = shape
	_stand_query.collision_mask = 1
	_stand_query.exclude = exclude

func reset() -> void:
	active = false
	progress = 0.0
	duration = 0.20
	cooldown = 0.0
	queued_roll = false
	queued_roll_dir = Vector3.ZERO
	start_pos = Vector3.ZERO
	target_pos = Vector3.ZERO
	ledge_point = Vector3.ZERO
	ledge_normal = Vector3.FORWARD
	exit_velocity = Vector3.ZERO
	_wind_offset = Vector3.ZERO

func cancel() -> void:
	if not active:
		return
	active = false
	progress = 0.0
	queued_roll = false
	queued_roll_dir = Vector3.ZERO
	cooldown = MANTLE_COOLDOWN

func queue_vault_roll(wish_dir: Vector3) -> void:
	queued_roll = true
	queued_roll_dir = wish_dir

func tick_cooldowns(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)

func try_start(
	wish_dir: Vector3,
	grounded: bool,
	crouch_held: bool,
	locomotion: String,
	combat_state: String,
	refresh_air_cb: Callable
) -> bool:
	if active or grounded or crouch_held or cooldown > 0.0:
		return false
	if combat_state == "MELEE_SLAM_DIVE":
		return false
	if locomotion == "WALL_LATCH" or locomotion == "ROLL" or locomotion == "HARD_LAND" or locomotion == "AIM_GLIDE":
		return false
	# Do not hijack strong upward launches in open air; however, when wall-climbing
	# up to a rooftop lip, always catch the top-out smoothly instead of overshooting back off the wall!
	var from_wall_climb := locomotion == "WALL_HOP"
	if not from_wall_climb and _body.velocity.y > 7.8 * sqrt(_config.mobility):
		return false

	var flat_vel := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
	var heading := wish_dir
	if heading.length_squared() < 0.01:
		if flat_vel.length_squared() < 2.25:
			return false
		heading = flat_vel.normalized()
	# Must actively approach a ledge rather than backing past one.
	var cam_fwd := _cam_rig.get_horizontal_forward()
	if wish_dir.length_squared() > 0.01 and wish_dir.dot(cam_fwd) < -0.25:
		return false

	var space := _body.get_world_3d().direct_space_state
	var feet := _body.global_position
	var reach := ParkourMovement.PLAYER_RADIUS + (0.72 if from_wall_climb else PROBE_DEPTH)

	# Probe at chest, knee, and head heights to catch both low lips and wall-climb top-outs.
	var found_wall := false
	var wall_pos := Vector3.ZERO
	var wall_n := Vector3.ZERO
	for h_off: float in PROBE_HEIGHTS:
		_forward_ray.from = feet + Vector3.UP * h_off
		_forward_ray.to = _forward_ray.from + heading * reach
		var hit := space.intersect_ray(_forward_ray)
		if not hit.is_empty() and absf(hit.normal.y) <= 0.30:
			found_wall = true
			wall_pos = hit.position
			wall_n = hit.normal
			break
	if not found_wall:
		return false

	var wn := Vector3(wall_n.x, 0.0, wall_n.z).normalized()
	if wn.is_zero_approx() or heading.dot(-wn) < 0.42:
		return false

	# Cast downward slightly past the wall lip to locate a walkable top surface.
	var min_rise := 0.16 if from_wall_climb else MIN_LEDGE_HEIGHT
	var top_xy := Vector3(wall_pos.x, feet.y, wall_pos.z) - wn * (ParkourMovement.PLAYER_RADIUS + 0.16)
	_down_ray.from = top_xy + Vector3.UP * (MAX_LEDGE_HEIGHT + 0.18)
	_down_ray.to = top_xy + Vector3.UP * (min_rise - 0.10)
	var top_hit := space.intersect_ray(_down_ray)
	if top_hit.is_empty() or top_hit.normal.y < 0.72:
		return false

	var rise: float = top_hit.position.y - feet.y
	if rise < min_rise or rise > MAX_LEDGE_HEIGHT:
		return false

	# Ensure clear path above the current head to the ledge lip (no solid overhang blocking climb).
	_forward_ray.from = feet + Vector3.UP * (rise + 0.28)
	_forward_ray.to = top_hit.position + Vector3.UP * 0.28
	if not space.intersect_ray(_forward_ray).is_empty():
		return false

	var land := Vector3(top_hit.position.x, top_hit.position.y + 0.02, top_hit.position.z)
	_stand_query.transform = Transform3D(Basis.IDENTITY, land + Vector3.UP * (ParkourMovement.STAND_HEIGHT * 0.5 + 0.02))
	if not space.intersect_shape(_stand_query, 1).is_empty():
		return false

	active = true
	progress = 0.0
	queued_roll = false
	queued_roll_dir = Vector3.ZERO
	duration = clampf(0.14 + rise * 0.045, 0.15, 0.22) / lerpf(1.0, _config.mobility, 0.45)
	start_pos = feet
	target_pos = land
	_wind_offset = Vector3.ZERO
	# The smoothstep peaks at 1.63 times average speed. Leave some headroom
	# to clear the lip, but never make up all motion blocked by a wall in one tick.
	_max_horizontal_speed = 2.0 * Vector2(land.x - feet.x, land.z - feet.z).length() / duration
	ledge_point = Vector3(wall_pos.x, top_hit.position.y, wall_pos.z)
	ledge_normal = wn

	var carry_dir := heading if heading.dot(-wn) > 0.25 else -wn
	var carry_speed := maxf(_config.sprint_speed * 0.92, flat_vel.length() * 0.80)
	exit_velocity = carry_dir * minf(carry_speed, _config.slide_boost_speed)

	if refresh_air_cb.is_valid():
		refresh_air_cb.call()
	_cam_rig.add_dip_impulse(-1.2)
	_cam_rig.add_fov_kick(2.6)
	_audio.play_motion("mantle", _body.global_position)
	mantle_fx.emit(ledge_point, Vector3.UP)
	return true

func step(dt: float, wish_dir: Vector3, crouch_held: bool) -> bool:
	if not active:
		return false
	var speed_mult := 1.55 if queued_roll else 1.0
	progress = minf(1.0, progress + (dt * speed_mult) / maxf(duration, 0.01))
	# Crisp vault arc: climb vertically first (clear the lip), then glide smoothly forward onto the ledge.
	var vert_t := 1.0 - pow(1.0 - progress, 2.4)
	var horiz_t := smoothstep(0.08, 1.0, progress)
	var desired := Vector3(
		lerpf(start_pos.x, target_pos.x, horiz_t),
		lerpf(start_pos.y, target_pos.y, vert_t) + sin(progress * PI) * 0.09,
		lerpf(start_pos.z, target_pos.z, horiz_t)
	)
	_body.velocity = (desired + _wind_offset - _body.global_position) / maxf(dt, 0.0001)
	var flat := Vector2(_body.velocity.x, _body.velocity.z).limit_length(_max_horizontal_speed * speed_mult)
	_body.velocity.x = flat.x
	_body.velocity.z = flat.y
	if progress >= 1.0:
		active = false
		cooldown = MANTLE_COOLDOWN
		var out_dir := wish_dir if wish_dir.length_squared() > 0.01 else exit_velocity.normalized()
		var out_spd := exit_velocity.length()
		if crouch_held:
			out_spd = maxf(out_spd, _config.slide_boost_speed * 0.92)
		_body.velocity = Vector3(out_dir.x * out_spd, -0.4, out_dir.z * out_spd)
		return true
	return false

func after_wind_step(before: Vector3, dt: float) -> bool:
	# Carry only displacement that survived the sweep. The next arc sample
	# must not pull us back to the original line, or bank wind behind a wall.
	var carried := _body.global_position - before - _body.velocity * dt
	carried.y = 0.0
	if _body.is_on_wall():
		var normal := _body.get_wall_normal()
		normal.y = 0.0
		carried = carried.slide(normal.normalized())
	_wind_offset += carried.limit_length(ParkourMovement.Wind.SPEED * dt)
	# A following wind helps clear the lip. Crosswind or a headwind can
	# pull us beyond arm's reach instead, including during a queued roll.
	var miss := _wind_offset - ledge_normal * minf(0.0, _wind_offset.dot(ledge_normal))
	if miss.length_squared() <= ParkourMovement.PLAYER_RADIUS * ParkourMovement.PLAYER_RADIUS:
		return false
	cancel()
	# The climb's vertical correction is not jump momentum.
	_body.velocity.y = minf(_body.velocity.y, 0.0)
	_body.velocity = _body.velocity.limit_length(exit_velocity.length())
	return true
