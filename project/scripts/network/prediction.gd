extends RefCounted

const Wire = preload("res://scripts/network/room_protocol.gd")
const Frame = preload("res://scripts/player/player_input_frame.gd")
var _player: PlayerController
var _phase := 0
var _frame := Frame.new()
var _edges := 0
var _shift := 0
var _history := PackedByteArray()
var _combat_history := PackedByteArray()
var _combat_edges := 0
var _last_command := 0
var _positions := {}
var _ack := 0
var _remaining := Vector3.ZERO
var _offset := Vector3.ZERO
var _stalled := 0
var life := 0

func start(player: PlayerController, spawn_id := 0) -> void:
	_player = player
	life = spawn_id
	_history.resize(Wire.HISTORY)
	_combat_history.resize(Wire.HISTORY)
	player.input_buf.movement_edge.connect(record)
	player.combat_edge.connect(record_combat)

func respawn(s: Dictionary, face_spawn := false) -> void:
	# Keep the command sequence monotonic, but don't replay any displacement
	# or pending presses from the previous life, even if a snapshot was lost.
	life = s.life
	_history.fill(0)
	_combat_history.fill(0)
	_combat_edges = 0
	_last_command = 0
	_edges = 0
	_shift = 0
	_positions.clear()
	_offset = Vector3.ZERO
	_remaining = Vector3.ZERO
	_stalled = 0
	var yaw: float = s.yaw if face_spawn else _player.yaw
	var pitch: float = s.pitch if face_spawn else _player.pitch
	_player.spawn_pos = s.pos
	_player.reset_position()
	_player.yaw = yaw
	_player.pitch = pitch
	_player.velocity = s.vel
	_player.snap_camera()

func stop() -> void:
	_player.input_buf.movement_edge.disconnect(record)
	_player.combat_edge.disconnect(record_combat)

func record(edge: int) -> void:
	# Up to four ordered presses per network step (including a double tap).
	if _shift < 8:
		_edges |= edge << _shift
		_shift += 2

func record_combat(bit: int) -> void:
	# Match the local trigger queue: a later melee or shot supersedes the
	# opposite action if both landed between network samples.
	if bit & 1: _combat_edges &= ~4
	if bit & 4: _combat_edges &= ~1
	_combat_edges |= bit & Wire.PRESS_MASK

func sample(view_tick := 0) -> PackedByteArray:
	var controls := _player.input_buf
	# Replays supply command frames directly instead of emitting input events.
	if controls.command:
		var pressed := controls.command.buttons & ~_last_command
		if pressed & Frame.BTN_FIRE: record_combat(1)
		if pressed & Frame.BTN_RELOAD: record_combat(2)
		if pressed & Frame.BTN_MELEE: record_combat(4)
		_last_command = controls.command.buttons
	else:
		_last_command = 0
	_phase += Wire.RATE
	if _phase < Engine.physics_ticks_per_second:
		return PackedByteArray()
	_phase -= Engine.physics_ticks_per_second
	_frame.tick += 1
	_frame.yaw = _player.yaw
	_frame.pitch = _player.pitch
	_frame.move_axes = controls.move_axes()
	_frame.buttons = 0
	if controls.wants_crouch(): _frame.buttons |= Frame.BTN_CROUCH
	if controls.is_jump_held(): _frame.buttons |= Frame.BTN_JUMP
	if controls.wants_sprint(): _frame.buttons |= Frame.BTN_SPRINT
	if controls.is_aim_held(): _frame.buttons |= Frame.BTN_AIM
	var secondary := _player.active_weapon == "blade" or _player.selected_gun == _player.combat_sys.secondary_gun
	if controls.command and controls.command.weapon_slot >= 0:
		secondary = controls.command.weapon_slot == 1
	var combat := _combat_edges
	if controls.is_fire_held(): combat |= Wire.HOLD_FIRE
	if secondary: combat |= Wire.SECONDARY
	_combat_history.insert(0,combat)
	_combat_history.resize(Wire.HISTORY)
	_combat_edges = 0
	_history.insert(0, _edges)
	_history.resize(Wire.HISTORY)
	_edges = 0
	_shift = 0
	_positions[_frame.tick] = _player.position - _offset
	_positions.erase(_frame.tick-96)
	return Wire.encode(_frame, _history, life, _combat_history, view_tick,
		_player.camera.global_position, -_player.camera.global_basis.z)

func reconcile(s: Dictionary) -> void:
	if s.ack <= _ack or not _positions.has(s.ack): return
	_ack = s.ack
	# Compare at the acknowledged input, preserving displacement since then.
	# Subtract corrections already applied since that sample to avoid feedback.
	_remaining = s.pos - (_positions[_ack] + _offset)
	# A small persistent mismatch on opposite sides of a curb cannot be
	# resolved by sweeping toward the server through solid geometry.
	var wind := _player.movement.wind
	var resting: bool = (not wind or not wind.pulling) and (s.flags & 1) and (
		s.vel.length_squared() < 0.25 and _player.is_on_floor() and _player.velocity.length_squared() < 0.25)
	_stalled = _stalled+1 if resting and _remaining.length_squared() > 0.01 else 0
	if _remaining.length_squared() < 0.0016:
		_remaining = Vector3.ZERO
	elif _remaining.length_squared() > 4.0 or _stalled >= 5:
		_stalled = 0
		_player.movement.reset()
		_player.input_buf.clear_pending_actions()
		_player.velocity = s.vel
		_player.position = s.pos
		_player.snap_camera()
		_positions.clear()
		_offset = Vector3.ZERO
		_remaining = Vector3.ZERO

func correct(dt: float) -> void:
	if _remaining.is_zero_approx(): return
	var delta := _remaining * (1.0 - exp(-20.0*dt))
	if _remaining.length_squared() < 0.0001: delta = _remaining
	# Slide the correction up to solids, never smoothly pull through a wall.
	var hit := _player.move_and_collide(delta, true)
	if hit: delta = hit.get_travel()
	_player.position += delta
	_offset += delta
	_remaining -= delta
