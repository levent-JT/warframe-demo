extends CharacterBody3D

const Wire = preload("res://scripts/network/room_protocol.gd")
const Frame = preload("res://scripts/player/player_input_frame.gd")
const Cancel = preload("res://scripts/player/action_cancel_policy.gd")

var slot: int
var profile: PackedByteArray
var motor := ParkourMovement.new()
var view := PlayerCameraRig.new()
var controls := PlayerInputBuffer.new()
var ack := 0
var aim := false
var launch := 0
var _spawn: Vector3
var _next: Frame
var _packet: PackedByteArray
var _silent_ticks := 0

func setup(id: int, hello: PackedByteArray, spawn: Vector3, silent: TacticalAudio) -> void:
	slot = id
	profile = hello
	_spawn = spawn
	var cfg := ParkourConfig.new()
	cfg.mobility = profile[5]*0.1
	view.config = cfg
	controls.setup(cfg, null)
	controls.command = Frame.new()
	var collider := ParkourMovement.attach_capsule(self)
	motor.setup(self, collider.shape, collider, cfg, silent, controls, view, _cancel, _ignore)
	motor.bullet_jump_fx.connect(func(_pos, _dir): _launch(1))
	motor.double_jump_fx.connect(func(_pos): _launch(2))
	motor.wall_hop_fx.connect(func(_pos, _normal): _launch(3))
	_reset()

func _launch(kind: int) -> void:
	launch = ((launch + 4) & 252) | kind

func _reset() -> void:
	position = _spawn
	velocity = Vector3.ZERO
	controls.reset()
	motor.reset()

func _cancel(label: String) -> bool:
	return Cancel.cancel_for(label, null, motor, view, controls, _ignore)

func _ignore(_from: String, _to: String) -> void:
	pass

func receive(b: PackedByteArray) -> bool:
	var f := Wire.decode(b)
	if not f or f.tick <= ack or f.tick > ack + 256 or (_next and f.tick <= _next.tick):
		return false
	_next = f
	_packet = b
	return true

func _advance_input() -> void:
	if not _next:
		_silent_ticks += 1
		if _silent_ticks == 5:
			controls.command = Frame.new()
			controls.clear_pending_actions()
		return
	controls.command = _next
	view.yaw = _next.yaw
	view.pitch = _next.pitch
	# Oldest first, then commit the ACK once. Only repeat recent edges.
	var depth := mini(Wire.HISTORY, _next.tick - ack)
	if _silent_ticks >= Wire.HISTORY:
		depth = 1
	for i in range(depth-1, -1, -1):
		var events := _packet[16+i]
		while events != 0:
			var edge := events & 3
			if edge: controls.push_edge(edge)
			events >>= 2
	ack = _next.tick
	_next = null
	_silent_ticks = 0

func simulate(dt: float) -> void:
	_advance_input()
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
	motor.execute_locomotion(dt, wish, grounded, low, aim, "NONE", Vector3.ZERO, _no_hit)
	motor.begin_move_and_slide()
	move_and_slide()
	if motor.finish_move_and_slide(low, "NONE", Callable()):
		_reset()

func _no_hit(_origin: Vector3, _dir: Vector3) -> int:
	return 0
