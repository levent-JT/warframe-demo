extends Node3D

# Client-only presentation and clock. The authoritative server only owns Chant.
const Chant = preload("res://scripts/world/wind_chant.gd")
const Vortex = preload("res://scripts/world/vfx/wind_vortex.gd")
const Cue = preload("res://scripts/core/audio/wind_cue.gd")
var wind: Chant
var zone: Chant.Zone
var running := true:
	set(value):
		running = value
		if not running and _cue:
			_cue.stop()
var _remote := false
var _player: PlayerController
var _vortex: Vortex
var _cue: Cue
var _announced := 0
var _playing := false

func setup(player: PlayerController, state: Chant, remote: bool) -> void:
	process_physics_priority = -10
	_remote = remote
	_player = player
	wind = state
	_player.movement.wind = state
	_cue = Cue.new()
	add_child(_cue)
	if DisplayServer.get_name() != "headless":
		_vortex = Vortex.new()
		_vortex.visible = false
		add_child(_vortex)
		_vortex.configure()

func _physics_process(dt: float) -> void:
	if not running: return
	if _remote:
		if wind.active: wind.advance_effect(dt)
	else:
		wind.advance(dt, get_world_3d().direct_space_state, zone)

func _process(_dt: float) -> void:
	if not running: return
	if not wind.active:
		if _playing:
			_playing = false
			if _vortex: _vortex.visible = false
			_cue.stop()
		return
	_playing = true
	if _announced != wind.serial:
		_announced = wind.serial
		if wind.age < 0.6:
			_cue.call_out(_player.config)
	_cue.mix(wind.age, _player.global_position.distance_to(wind.center))
	if _vortex:
		_vortex.visible = wind.pulling
		if wind.pulling:
			_vortex.present(wind.center, wind.age - Chant.WARNING, Chant.DURATION)

func detach() -> void:
	running = false
	if is_instance_valid(_player) and _player.movement.wind == wind:
		_player.movement.wind = null

func _exit_tree() -> void:
	detach()
