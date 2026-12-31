class_name CharacterFacingController
extends RefCounted

const Pose = preload("res://scripts/characters/parkour_pose.gd")

# Owns Warframe 3P free-run body yaw rotation & natural subtle head-glance tracking
# (extracted from RunnerRig so combat-locked vs free-running orientation stays modular).

var facing_yaw: float = 0.0
var prev_facing_yaw: float = 0.0
var head_gaze_yaw: float = 0.0
var _yaw_speed := 0.0
var _hold_time := 0.0
var _keep_heading := false
var _glance_speed := 0.0


func reset() -> void:
	facing_yaw = 0.0
	prev_facing_yaw = 0.0
	head_gaze_yaw = 0.0
	_yaw_speed = 0.0
	_hold_time = 0.0
	_keep_heading = false
	_glance_speed = 0.0


func sample_player(p: PlayerController, firing_timer: float, sampled: bool, dt: float) -> void:
	var flat_vel := Vector3(p.velocity.x, 0.0, p.velocity.z)
	var flat_spd := flat_vel.length()
	# A radial sweep has no aim axis. Keep its base on the slide heading
	# instead of adding a second turn toward the camera on sideways slides.
	var sweeping := p.combat == "MELEE_SPIN" and p.locomotion in ["SLIDE","AIR_SLIDE"]
	var combat_locked := (
		p.input_buf.is_aim_held()
		or p.cam_rig.wants_ads(p.input_buf.is_aim_held())
		or p.ads_blend > 0.05
		or firing_timer > 0.0
		or p.input_buf.is_fire_held()
		or p.recoil_kick > 0.025
		or p.reload_timer > 0.0
		or (p.combat != "NONE" and not sweeping)
		or p.locomotion in ["AIM_GLIDE", "WALL_LATCH", "WALL_HOP", "BULLET_JUMP", "MANTLE", "HARD_LAND"]
		or (p.locomotion == "ROLL" and p.roll_kind in ["BACKFLIP", "SIDE_L", "SIDE_R"])
	)
	var target_yaw := p.yaw
	# IDLE is reported as soon as movement input stops. Finish braking on
	# the old heading. Only a free run can leave us facing away at rest.
	var coasting := p.locomotion == "IDLE" and _hold_time > 0.0 and not combat_locked
	var can_turn := coasting or p.locomotion in ["RUN", "SPRINT", "CROUCH", "SLIDE", "AIR_SLIDE", "ROLL", "DOUBLE_JUMP", "AIR"]
	var free_facing := not combat_locked and flat_spd > 0.55 and can_turn
	# Briefly keep the last heading while braking or crossing zero on a reversal.
	_hold_time = maxf(0.0, _hold_time - dt) if sampled and not combat_locked else 0.0
	if free_facing:
		target_yaw = atan2(-flat_vel.x, -flat_vel.z)
		_hold_time = 0.09
		_keep_heading = true
	elif _hold_time > 0.0 and flat_spd <= 0.55:
		target_yaw = facing_yaw
	elif _keep_heading and sampled and not combat_locked and p.locomotion == "IDLE" \
			and absf(angle_difference(facing_yaw, p.yaw)) > 0.20:
		# The camera may orbit a stopped runner. Resume the standing pivot
		# once it lines up again, or immediately on a combat input.
		target_yaw = facing_yaw
	else:
		_keep_heading = false
	if not sampled:
		facing_yaw = target_yaw
		prev_facing_yaw = target_yaw
		_yaw_speed = 0.0
	else:
		prev_facing_yaw = facing_yaw
		var diff := angle_difference(facing_yaw, target_yaw)
		# At the antipode, small velocity noise must not swap the turning side.
		if free_facing and absf(diff) > PI - 0.10 and absf(_yaw_speed) > 0.5:
			diff = signf(_yaw_speed) * absf(diff)
		# Bound the spring's target offset so a 180-degree reversal cannot
		# inject a full turn's worth of angular velocity into the first tick.
		var response := 56.0 if combat_locked else (26.0 if free_facing else 16.0)
		var max_speed := 22.0 if combat_locked else (11.0 if free_facing else 6.0)
		var reach := 2.0 * max_speed / response
		var turn := Pose.follow(Vector2(0.0, _yaw_speed), clampf(diff, -reach, reach), response, dt)
		_yaw_speed = turn.y
		facing_yaw = wrapf(facing_yaw + turn.x, -PI, PI)

	var cam_rel := angle_difference(facing_yaw, p.yaw)
	var glance_goal := clampf(cam_rel * 0.45, -0.56, 0.56) * (1.0 - smoothstep(1.65, 2.35, absf(cam_rel))) if free_facing else 0.0
	# Look into the running line before the pelvis finishes rotating.
	# Camera awareness fades at speed and when crossing the antipode.
	var running := smoothstep(2.0, 6.2, flat_spd) if free_facing and (coasting or p.locomotion in ["RUN", "SPRINT"]) else 0.0
	var heading_error := angle_difference(facing_yaw, target_yaw)
	var lead := clampf(heading_error * 0.55, -0.36, 0.36) * (1.0 - smoothstep(1.85, 2.85, absf(heading_error)))
	glance_goal = lerpf(glance_goal, lead + 0.20 * glance_goal, running)
	var glance := Pose.follow(Vector2(head_gaze_yaw, _glance_speed), glance_goal, 28.0 + 15.0 * running, dt)
	head_gaze_yaw = glance.x
	_glance_speed = glance.y


func interpolated_yaw(alpha: float) -> float:
	return lerp_angle(prev_facing_yaw, facing_yaw, alpha)
