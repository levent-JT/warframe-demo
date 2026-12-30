class_name CharacterFacingController
extends RefCounted

# Owns Warframe 3P free-run body yaw rotation & natural subtle head-glance tracking
# (extracted from RunnerRig so combat-locked vs free-running orientation stays modular).

var facing_yaw: float = 0.0
var prev_facing_yaw: float = 0.0
var head_gaze_yaw: float = 0.0


func reset() -> void:
	facing_yaw = 0.0
	prev_facing_yaw = 0.0
	head_gaze_yaw = 0.0


func sample_player(p: PlayerController, firing_timer: float, sampled: bool, dt: float) -> void:
	var flat_vel := Vector3(p.velocity.x, 0.0, p.velocity.z)
	var flat_spd := flat_vel.length()
	var combat_locked := (
		p.input_buf.is_aim_held()
		or p.cam_rig.wants_ads(p.input_buf.is_aim_held())
		or p.ads_blend > 0.05
		or firing_timer > 0.0
		or p.input_buf.is_fire_held()
		or p.recoil_kick > 0.025
		or p.reload_timer > 0.0
		or p.combat != "NONE"
		or p.locomotion in ["AIM_GLIDE", "WALL_LATCH", "WALL_HOP", "BULLET_JUMP", "MANTLE", "HARD_LAND"]
		or (p.locomotion == "ROLL" and p.roll_kind in ["BACKFLIP", "SIDE_L", "SIDE_R"])
	)
	var target_yaw := p.yaw
	var free_facing := (not combat_locked) and flat_spd > 0.55 and p.locomotion in ["RUN", "SPRINT", "CROUCH", "SLIDE", "AIR_SLIDE", "ROLL", "DOUBLE_JUMP", "AIR"]
	if free_facing:
		target_yaw = atan2(-flat_vel.x, -flat_vel.z)
	if not sampled:
		facing_yaw = target_yaw
		prev_facing_yaw = target_yaw
	else:
		prev_facing_yaw = facing_yaw
		var diff := angle_difference(facing_yaw, target_yaw)
		if (not free_facing) and absf(diff) < 0.015:
			facing_yaw = target_yaw
		else:
			var yaw_rate_k := 17.5 if p.locomotion in ["SLIDE", "AIR_SLIDE", "ROLL"] else (14.5 if free_facing else (28.0 if combat_locked else 11.0))
			var max_step := (22.0 if combat_locked else 16.0) * dt
			facing_yaw = wrapf(facing_yaw + clampf(diff * (1.0 - exp(-yaw_rate_k * dt)), -max_step, max_step), -PI, PI)

	var cam_rel := angle_difference(facing_yaw, p.yaw)
	var glance_goal := clampf(cam_rel * 0.45, -0.56, 0.56) * (1.0 - smoothstep(1.65, 2.35, absf(cam_rel))) if free_facing else 0.0
	head_gaze_yaw = lerpf(head_gaze_yaw, glance_goal, 1.0 - exp(-12.0 * dt))


func interpolated_yaw(alpha: float) -> float:
	return lerp_angle(prev_facing_yaw, facing_yaw, alpha)
