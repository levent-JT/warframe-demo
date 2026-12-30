extends RefCounted

# Apply buffered edges in one place. No controller references are retained
# across ticks. Return the grounding state to use for continuous movement.
static func resolve(
	motor: ParkourMovement, body: CharacterBody3D, input: PlayerInputBuffer,
	wish_dir: Vector3, grounded: bool, crouch_held: bool, space_held: bool,
	aim_held: bool, emit_cancel: Callable
) -> bool:
	var wall := motor.wall
	var maneuvers := motor.maneuvers
	var mantle := motor.mantle
	# The latch correction is not player momentum. Discard it before
	# rolls choose a heading or jumps sample the incoming speed.
	if motor.locomotion == "WALL_LATCH":
		var inbound := minf(0.0, body.velocity.dot(motor.last_wall_normal))
		body.velocity -= motor.last_wall_normal * inbound
	wall.update_hold(wish_dir, space_held)
	var can_ground_jump: bool = grounded or input.coyote_timer > 0.0
	# Bullet Jump triggers strictly by pressing Jump while crouching or sliding (ground crouch,
	# ground slide, OR mid-air crouch / air slide). Pressing Jump then Crouch performs Air Slide!
	var is_crouch_jumping := input.wants_bullet_jump(crouch_held or motor.crouching or motor.locomotion in ["SLIDE", "AIR_SLIDE"])
	var h_speed: float = motor.get_horizontal_speed()
	var linked_jump := maneuvers.chain_window > 0.0 and input.jump_buffer > 0.0 and motor.double_jump_available
	# A press against a contacted face can redirect a launch immediately.
	# A nearby probe alone must not eat a queued double jump.
	var wall_redirect := not grounded and motor.locomotion == "BULLET_JUMP" and input.jump_buffer > 0.0 and wall.wall_probe_hit and body.is_on_wall()
	var auto_hop := space_held and not wall.pulling_away(wish_dir) and motor.roll_timer <= 0.0 and input.roll_buffer <= 0.0 and not maneuvers.steering()

	# Warframe non-locking mantle cancel: jump or roll straight out of a ledge vault.
	if mantle.active:
		if input.jump_buffer > 0.0:
			mantle.cancel()
			if is_crouch_jumping and motor.bullet_jump_available and maneuvers.bullet_jump_cooldown <= 0.0:
				maneuvers.perform_bullet_jump(true, maxf(h_speed, mantle.exit_velocity.length()))
				motor.bullet_jump_available = false
				motor.air_roll_available = true
				motor.locomotion = "BULLET_JUMP"
				wall.lockout_after_bullet_jump()
			else:
				emit_cancel.call("VAULT", "JUMP")
				body.velocity.x = mantle.exit_velocity.x * 1.08
				body.velocity.z = mantle.exit_velocity.z * 1.08
				maneuvers.perform_ground_jump()
				motor.air_roll_available = true
				motor.locomotion = "AIR"
			return false
		if input.roll_buffer > 0.0 and maneuvers.roll_timer <= 0.0 and maneuvers.roll_cooldown <= 0.0:
			var roll_dir := wish_dir if wish_dir.length_squared() > 0.01 else -mantle.ledge_normal
			var into_ledge := roll_dir.dot(-mantle.ledge_normal) > 0.25
			if into_ledge and body.global_position.y < mantle.ledge_point.y - 0.12:
				# Finish vaulting rapidly over the lip, then explode immediately into a full-speed Vault Roll on top!
				mantle.queue_vault_roll(wish_dir)
				input.consume_roll()
				return false
			mantle.cancel()
			emit_cancel.call("VAULT", "ROLL")
			maneuvers.perform_roll(wish_dir, false, maxf(h_speed, mantle.exit_velocity.length()), aim_held, motor.aim_glide_energy)
			motor.air_roll_available = false
			motor.update_capsule_stance(crouch_held)
			motor.locomotion = "ROLL"
			return false

	# Warframe exact jump economy:
	# - Ground Bullet Jump consumes BJ only (Double Jump remains available in air).
	# - Mid-Air Bullet Jump consumes BOTH BJ & Double Jump (1 air jump total).
	# - Mid-Air Double Jump consumes BOTH Double Jump & BJ (cannot BJ after Double Jump!).
	# - Bullet Jump respects brief internal CD (0.45s) to prevent floor/ramp/ceiling BJ spamming.
	var can_bj_now: bool = motor.bullet_jump_available and maneuvers.bullet_jump_cooldown <= 0.0
	if input.jump_buffer > 0.0 and is_crouch_jumping and can_bj_now:
		var from_ground_or_latch := can_ground_jump or motor.locomotion == "WALL_LATCH"
		var wall_n := motor.last_wall_normal if motor.locomotion == "WALL_LATCH" else Vector3.ZERO
		maneuvers.perform_bullet_jump(from_ground_or_latch, h_speed, wall_n)
		motor.bullet_jump_available = false
		if not from_ground_or_latch:
			motor.double_jump_available = false
		motor.air_roll_available = true
		motor.locomotion = "BULLET_JUMP"
		wall.lockout_after_bullet_jump()
		grounded = false
	elif wall_redirect or (not linked_jump and wall.can_wall_hop(grounded, auto_hop, motor.locomotion)):
		maneuvers.stop_air_chain()
		wall.perform_wall_hop(wish_dir, space_held, h_speed, motor.refresh_air_resources)
		motor.locomotion = "WALL_HOP"
	elif input.jump_buffer > 0.0 and can_ground_jump:
		maneuvers.perform_ground_jump()
		motor.air_roll_available = true
		motor.locomotion = "AIR"
		grounded = false
	elif input.jump_buffer > 0.0 and not grounded and motor.double_jump_available:
		maneuvers.perform_double_jump(wish_dir, h_speed)
		motor.double_jump_available = false
		motor.bullet_jump_available = false
		motor.air_roll_available = true
		motor.locomotion = "DOUBLE_JUMP"

	# Warframe exact Dodge/Roll rule:
	# - Cannot self-cancel mid-roll (must finish active roll; input buffer chains seamlessly on frame 0 after end).
	# - Ground rolls have 0 post-roll cooldown; Mid-Air rolls are strictly ONCE per air phase!
	var can_roll_now := maneuvers.roll_timer <= 0.0 and maneuvers.roll_cooldown <= 0.0 and (grounded or motor.air_roll_available)
	if input.roll_buffer > 0.0 and can_roll_now:
		# Slow frames may deliver jump, second jump and roll together.
		# Apply the queued lift first only if the roll came after both.
		if input.roll_after_jump_pair and input.jump_buffer > 0.0 and not grounded and motor.double_jump_available:
			maneuvers.perform_double_jump(wish_dir, motor.get_horizontal_speed())
			motor.double_jump_available = false
			motor.bullet_jump_available = false
			motor.air_roll_available = true
		maneuvers.perform_roll(wish_dir, grounded, motor.get_horizontal_speed(), aim_held, motor.aim_glide_energy)
		if not grounded:
			motor.air_roll_available = false
		elif maneuvers.roll_kind == "BACKFLIP":
			# Ground backflip launches cleanly off the floor; still counts as this hop's roll so you can't double-roll in the hop!
			grounded = false
			motor.air_roll_available = false
		motor.update_capsule_stance(crouch_held)
		motor.locomotion = "ROLL"

	return grounded
