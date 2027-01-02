extends CharacterBody3D

const Wire = preload("res://scripts/network/room_protocol.gd")
const Frame = preload("res://scripts/player/player_input_frame.gd")
const Cancel = preload("res://scripts/player/action_cancel_policy.gd")
const Arsenal = preload("res://scripts/network/server_arsenal.gd")

var slot: int
var profile: PackedByteArray
var motor := ParkourMovement.new()
var view := PlayerCameraRig.new()
var controls := PlayerInputBuffer.new()
var vitals := Wire.HealthShield.new()
var arsenal := Arsenal.new()
var score := 0
var protection := 0.0
var aim_origin := Vector3.ZERO
var aim_direction := Vector3.FORWARD
var blast_origin := Vector3.ZERO
var kick_origin := Vector3.ZERO
var kick_direction := Vector3.FORWARD
var _kick_wait := 0.0
var view_tick := 0
var life := 0
var ack := 0
var aim := false
var launch := 0
var _next: Frame
var _packet: PackedByteArray
var _silent_ticks := 0
var _buttons := 0
var _edges := 0

func setup(id: int, hello: PackedByteArray, spawn: Vector3, silent: TacticalAudio) -> void:
	slot = id
	profile = hello
	var cfg := ParkourConfig.new()
	cfg.mobility = profile[5]*0.1
	vitals.reset(cfg.get_max_health())
	arsenal.setup(WeaponSpecs.GUN_ORDER[profile[4]], Wire.secondary_for(profile), silent)
	view.config = cfg
	controls.setup(cfg, null)
	var collider := ParkourMovement.attach_capsule(self)
	motor.setup(self, collider.shape, collider, cfg, silent, controls, view, _cancel, _ignore)
	motor.bullet_jump_fx.connect(_bullet_jump)
	motor.double_jump_fx.connect(func(_pos): _launch(2))
	motor.wall_hop_fx.connect(func(_pos, _normal): _launch(3))
	_reset(spawn)

func _launch(kind: int) -> void:
	launch = ((launch + 4) & 252) | kind

func respawn(spawn: Vector3, poison := false) -> void:
	life = (life + 1) & 7
	if poison: life |= Wire.POISON_RESPAWN
	vitals.reset()
	arsenal.reset()
	_reset(spawn)

func _reset(spawn: Vector3) -> void:
	position = spawn
	velocity = Vector3.ZERO
	aim = false
	# ACK numbers remain monotonic across lives. A queued old-life tap must
	# not survive if another player eliminated this runner earlier in a tick.
	_next = null
	_packet = PackedByteArray()
	_silent_ticks = 0
	_buttons = 0
	_edges = 0
	_kick_wait = 0.0
	view_tick = 0
	aim_origin = spawn
	aim_direction = view.get_horizontal_forward()
	controls.command = Frame.new()
	controls.reset()
	motor.reset()

func _cancel(label: String) -> bool:
	arsenal.cancel_for(label)
	return Cancel.cancel_for(label, null, motor, view, controls, _ignore)

func _ignore(_from: String, _to: String) -> void:
	pass

func receive(b: PackedByteArray) -> bool:
	var f := Wire.decode(b, life)
	if not f or f.tick <= ack or f.tick > ack + 256 or (_next and f.tick <= _next.tick):
		return false
	_next = f
	_packet = b
	return true

func _advance_input() -> void:
	_edges = 0
	if not _next:
		_silent_ticks += 1
		if _silent_ticks == 5:
			arsenal.suspend_input()
			controls.command = Frame.new()
			controls.clear_pending_actions()
			_buttons &= Arsenal.SECONDARY
		return
	controls.command = _next
	view.yaw = _next.yaw
	view.pitch = _next.pitch
	aim_origin = Wire.aim_point(_packet)
	aim_direction = Wire.aim_ray(_packet).normalized()
	view_tick = _packet.decode_u32(Wire.VIEW_TICK)
	_buttons = _next.weapon_slot * Arsenal.SECONDARY
	if _next.has_button(Frame.BTN_FIRE): _buttons |= Arsenal.FIRE
	if _next.has_button(Frame.BTN_AIM): _buttons |= Arsenal.AIM
	# Oldest first, then commit the ACK once. Only repeat recent edges.
	var depth := mini(Wire.HISTORY, _next.tick - ack)
	if _silent_ticks >= Wire.HISTORY:
		depth = 1
	for i in range(depth-1, -1, -1):
		# Coalesce only unacknowledged edges for the currently held slot.
		# A delayed click cannot fire a newly switched weapon.
		var combat := _packet[Wire.COMBAT_INPUT+i]
		if (combat & Wire.SECONDARY) == (_packet[Wire.COMBAT_INPUT] & Wire.SECONDARY):
			if combat & Arsenal.TAP: _edges &= ~Arsenal.MELEE
			if combat & Arsenal.MELEE: _edges &= ~Arsenal.TAP
			_edges |= combat & Wire.PRESS_MASK
		var events := _packet[Wire.MOVE_EDGES+i]
		while events != 0:
			var edge := events & 3
			if edge: controls.push_edge(edge)
			events >>= 2
	ack = _next.tick
	_next = null
	_silent_ticks = 0

func simulate(dt: float) -> bool:
	_advance_input()
	_kick_wait = maxf(0.0, _kick_wait-dt)
	vitals.tick_regen(dt)
	controls.tick_buffers(dt)
	motor.tick_cooldowns(dt)
	var grounded := is_on_floor()
	controls.update_coyote(grounded, dt)
	motor.update_grounded_resources(grounded, dt)
	motor.probe_nearby_wall()
	var wish := controls.get_wish_dir(view.get_horizontal_forward(), view.get_horizontal_right())
	var low := controls.wants_crouch()
	aim = controls.is_aim_held()
	motor.update_capsule_stance(low)
	grounded = motor.process_priority_maneuvers(wish, grounded, low, controls.is_jump_held(), aim)
	arsenal.advance(self, dt, _buttons, _edges, grounded)
	var melee := arsenal.melee
	motor.execute_locomotion(dt, wish, grounded, low, aim, arsenal.combat, melee.slam_dive_dir,
		_jump_kick, melee.is_slam_windup(), melee.get_slam_dive_speed(), melee.get_slam_min_vy())
	return motor.move_step(dt, low, arsenal.combat, arsenal.land)

func _bullet_jump(pos: Vector3, _dir: Vector3) -> void:
	_launch(1)
	blast_origin = pos + Vector3.UP*0.9
	arsenal.strike.emit("BLAST",18.0,3.1,-1.0)

func _jump_kick(origin: Vector3, dir: Vector3) -> int:
	if _kick_wait > 0.0: return 0
	kick_origin = origin
	kick_direction = dir
	var stats := WeaponSpecs.get_melee_stats(arsenal.melee.selected_melee)
	arsenal.strike.emit("KICK",28.0,1.65,float(stats.get("hit_dot",0.22)))
	# AirControlSolver expects synchronous hits. Here all motors must finish
	# before the match resolves hits, so only a confirmed contact starts it.
	return 0

func kick_connected() -> void:
	_kick_wait = 0.40
