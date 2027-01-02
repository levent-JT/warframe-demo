extends RefCounted

const Wire = preload("res://scripts/network/room_protocol.gd")
const Frame = preload("res://scripts/player/player_input_frame.gd")
var _player: PlayerController
var _phase := 0
var _frame := Frame.new()
var _edges := 0
var _shift := 0
var _history := PackedByteArray()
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
	player.input_buf.movement_edge.connect(record)

func respawn(s: Dictionary) -> void:
	# Keep the command sequence monotonic, but don't replay any displacement
	# or pending presses from the previous life, even if a snapshot was lost.
	life = s.life
	_history.fill(0)
	_edges = 0
	_shift = 0
	_positions.clear()
	_offset = Vector3.ZERO
	_remaining = Vector3.ZERO
	_stalled = 0
	var yaw := _player.yaw
	var pitch := _player.pitch
	_player.spawn_pos = s.pos
	_player.reset_position()
	_player.yaw = yaw
	_player.pitch = pitch
	_player.velocity = s.vel
	_player.snap_camera()

func stop() -> void:
	_player.input_buf.movement_edge.disconnect(record)

func record(edge: int) -> void:
	# Up to four ordered presses per network step (including a double tap).
	if _shift < 8:
		_edges |= edge << _shift
		_shift += 2

func sample() -> PackedByteArray:
	_phase += Wire.RATE
	if _phase < Engine.physics_ticks_per_second:
		return PackedByteArray()
	_phase -= Engine.physics_ticks_per_second
	var controls := _player.input_buf
	_frame.tick += 1
	_frame.yaw = _player.yaw
	_frame.pitch = _player.pitch
	_frame.move_axes = controls.move_axes()
	_frame.buttons = 0
	if controls.wants_crouch(): _frame.buttons |= Frame.BTN_CROUCH
	if controls.is_jump_held(): _frame.buttons |= Frame.BTN_JUMP
	if controls.wants_sprint(): _frame.buttons |= Frame.BTN_SPRINT
	if controls.is_aim_held(): _frame.buttons |= Frame.BTN_AIM
	_history.insert(0, _edges)
	_history.resize(Wire.HISTORY)
	_edges = 0
	_shift = 0
	_positions[_frame.tick] = _player.position - _offset
	_positions.erase(_frame.tick-96)
	return Wire.encode(_frame, _history, life)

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
