class_name ViewmodelRecoilSpring
extends RefCounted

var _rng := RandomNumberGenerator.new()

# Analytic 6-DOF Critically-Damped Recoil Spring + Procedural Sway, Lag, Bob, Breathing & Parkour Roll.
# Tuned for Titanfall 2 / THE FINALS crisp, snappy, zero-mush FPS shooting feel.
# Zero heap allocations per frame and unconditionally stable across variable framerates.

var rec_pos := Vector3.ZERO
var rec_pos_vel := Vector3.ZERO
var rec_rot := Vector3.ZERO
var rec_rot_vel := Vector3.ZERO

var sway := Vector2.ZERO
var lag := Vector3.ZERO
var bob_time: float = 0.0
var breath_time: float = 0.0
var sprint_blend: float = 0.0
var swap_blend: float = 0.0
var gun_draw_kick: float = 0.0

# Per-frame evaluated procedural motion outputs
var bob_x: float = 0.0
var bob_y: float = 0.0
var breath_y: float = 0.0
var air_y_lag: float = 0.0

var _shot_parity: float = 1.0
var _ads_cached: float = 0.0
var _bob_amp_smooth: float = 0.0
var _wall_roll: float = 0.0


func add_mouse_sway(rel: Vector2) -> void:
	var gain := lerpf(0.000105, 0.000032, _ads_cached)
	var max_x := lerpf(0.042, 0.011, _ads_cached)
	var max_y := lerpf(0.036, 0.010, _ads_cached)
	sway.x = clampf(sway.x - rel.x * gain, -max_x, max_x)
	sway.y = clampf(sway.y + rel.y * gain, -max_y, max_y)


func trigger_swap() -> void:
	gun_draw_kick = 1.0
	rec_rot_vel = Vector3.ZERO
	rec_pos_vel = Vector3.ZERO


func apply_shot_impulse(gun_id: String, ads_blend: float) -> void:
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var ads_pos_scale := lerpf(1.0, 0.62, ads_blend)
	var ads_rot_scale := lerpf(1.0, 0.42, ads_blend)
	var ads_jitter_scale := lerpf(1.0, 0.22, ads_blend)

	var kp: Vector3 = spec["kick_pos"]
	var kpx := float(spec["kick_pos_jitter_x"])
	var kr: Vector3 = spec["kick_rot"]
	var krj: Vector2 = spec["kick_rot_jitter"]

	# Damp lingering velocity before injecting the fresh impulse so rapid full-auto bursts
	# feel crisp and rhythmic with zero mushy stacking or erratic sight wobble.
	rec_pos_vel *= 0.42
	rec_rot_vel *= 0.36
	rec_pos.z = minf(rec_pos.z, 0.032)

	_shot_parity = -_shot_parity
	var lat_x := (_shot_parity * 0.55 + _rng.randf_range(-0.45, 0.45)) * kpx * ads_jitter_scale
	var yaw_j := (_shot_parity * 0.45 + _rng.randf_range(-0.55, 0.55)) * krj.x * ads_jitter_scale
	var roll_j := (_shot_parity * 0.60 + _rng.randf_range(-0.40, 0.40)) * krj.y * ads_jitter_scale

	rec_pos_vel += Vector3(lat_x, kp.y * ads_rot_scale, kp.z * 1.12 * ads_pos_scale)
	rec_rot_vel += Vector3(kr.x * ads_rot_scale, yaw_j, roll_j)

	# Keep ultra-high-RPM weapons inside a crisp mechanical shoulder pocket
	rec_pos_vel.z = clampf(rec_pos_vel.z, -2.5, 3.6)
	rec_rot_vel.x = clampf(rec_rot_vel.x, -4.0, 6.2)


func step(player: PlayerController, dt: float) -> void:
	var safe_dt := maxf(dt, 0.0)
	var ads := clampf(player.ads_blend, 0.0, 1.0)
	_ads_cached = ads
	breath_time += safe_dt

	var target_swap := 1.0 if player.active_weapon == "blade" else 0.0
	swap_blend = lerpf(swap_blend, target_swap, 1.0 - exp(-34.0 * safe_dt))
	sway = sway.lerp(Vector2.ZERO, 1.0 - exp(-lerpf(17.5, 26.0, ads) * safe_dt))
	gun_draw_kick = lerpf(gun_draw_kick, 0.0, 1.0 - exp(-17.0 * safe_dt))

	# Analytic critically-damped 6-DOF spring integration with decoupled pos/rot stiffness:
	# crisp mechanical punch back into shoulder + dead-clean zero-overshoot return on target.
	var spec: Dictionary = WeaponSpecs.get_gun_spec(player.selected_gun)
	var base_omega := float(spec["recoil_omega"])
	var omega_pos := base_omega * lerpf(1.24, 1.48, ads)
	var omega_rot := base_omega * lerpf(1.16, 1.40, ads)

	var att_p := exp(-omega_pos * safe_dt)
	var pv := rec_pos_vel + rec_pos * omega_pos
	rec_pos = (rec_pos + pv * safe_dt) * att_p
	rec_pos_vel = (rec_pos_vel - pv * omega_pos * safe_dt) * att_p

	var att_r := exp(-omega_rot * safe_dt)
	var rv := rec_rot_vel + rec_rot * omega_rot
	rec_rot = (rec_rot + rv * safe_dt) * att_r
	rec_rot_vel = (rec_rot_vel - rv * omega_rot * safe_dt) * att_r

	rec_pos.z = clampf(rec_pos.z, -0.020, 0.052)
	rec_rot.x = clampf(rec_rot.x, -0.10, 0.16)
	rec_rot.y = clampf(rec_rot.y, -0.08, 0.08)
	rec_rot.z = clampf(rec_rot.z, -0.10, 0.10)

	# Locomotion inertia lag + subtle clean weapon roll during strafe, slide & wallrun
	var speed_local := player.camera.global_basis.inverse() * player.velocity
	var ads_lag_scale := lerpf(1.0, 0.34, ads)
	var target_lag := Vector3(
		-speed_local.x * 0.0022,
		-speed_local.y * 0.0014,
		-speed_local.z * 0.0016
	).limit_length(0.042) * ads_lag_scale

	var wall_target := 0.0
	var on_wall := (
		player.locomotion == "WALL_RUN"
		or player.locomotion == "WALL_HOP"
		or player.locomotion == "WALL_LATCH"
		or (not player.is_on_floor() and player.wall_probe_hit)
	)
	if on_wall:
		if player.wall_probe_side == "left":
			wall_target = 0.032
		elif player.wall_probe_side == "right":
			wall_target = -0.032
	_wall_roll = lerpf(_wall_roll, wall_target * lerpf(1.0, 0.28, ads), 1.0 - exp(-14.0 * safe_dt))
	target_lag.x += _wall_roll - player.slide_blend * 0.010 * ads

	lag = lag.lerp(target_lag, 1.0 - exp(-lerpf(13.5, 19.5, ads) * safe_dt))

	# Smoothly blended walk/sprint weapon bob, restrained breathing & silky vertical air inertia
	var h_speed := player.get_horizontal_speed()
	var grounded_moving := player.is_on_floor() and player.locomotion != "SLIDE"
	if grounded_moving and h_speed > 1.2:
		bob_time += safe_dt * (13.6 if player.locomotion == "SPRINT" else 9.4)

	var target_bob_amp := clampf(h_speed / 9.5, 0.0, 1.0) * (1.0 - ads * 0.92) if grounded_moving else 0.0
	_bob_amp_smooth = lerpf(_bob_amp_smooth, target_bob_amp, 1.0 - exp(-14.0 * safe_dt))
	bob_x = cos(bob_time * 0.5) * 0.0092 * _bob_amp_smooth
	bob_y = absf(sin(bob_time * 0.5)) * 0.0110 * _bob_amp_smooth

	breath_y = sin(breath_time * 2.0) * 0.0015 * (1.0 - ads * 0.72)

	var target_air_lag := clampf(-player.velocity.y * 0.0022, -0.036, 0.036) * (1.0 - ads * 0.82)
	air_y_lag = lerpf(air_y_lag, target_air_lag, 1.0 - exp(-16.0 * safe_dt))

	var sprint_target := 1.0 if (
		player.locomotion == "SPRINT"
		and player.reload_timer <= 0.0
		and player.recoil_kick < 0.035
	) else 0.0
	sprint_blend = lerpf(sprint_blend, sprint_target, 1.0 - exp(-18.0 * safe_dt))
