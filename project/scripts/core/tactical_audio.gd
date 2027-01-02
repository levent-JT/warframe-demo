class_name TacticalAudio
extends Node

var _rng := RandomNumberGenerator.new()

# Max distance is measured from the listener to the muzzle. Gameplay ranges are independent.
const SHOT_BUS := &"Gunshots"
const SHOT_UNIT_M := 8.0
const SHOT_MIX := {
	"flux_pulse":        {"db": -12.8, "range_m": 80.0},
	"double_shot":       {"db": -14.8, "range_m": 60.0}, # Two barrels can fire one physics step apart.
	"auto_shot":         {"db": -13.6, "range_m": 55.0},
	"pistol_shot":       {"db": -11.2, "range_m": 45.0},
	"smart_shot":        {"db": -11.0, "range_m": 45.0},
	"burst_pistol_shot": {"db": -11.6, "range_m": 45.0},
	"heavy_pistol_shot": {"db": -12.0, "range_m": 55.0},
	"smg_shot":          {"db": -12.2, "range_m": 50.0},
	"rifle_shot":        {"db": -11.6, "range_m": 68.0},
	"ak_shot":           {"db": -12.5, "range_m": 68.0},
	"marksman_shot":     {"db": -11.8, "range_m": 68.0},
	"lever_shot":        {"db": -14.5, "range_m": 68.0},
	"shotgun_shot":      {"db": -14.5, "range_m": 80.0}, # Heavy sniper report
	"anti_materiel":     {"db": -14.9, "range_m": 80.0},
}

const SoundBank = preload("res://scripts/core/audio/tactical_sound_bank.gd")
const SAMPLE_RATE = SoundBank.SAMPLE_RATE
const POOL_SIZE := 24

const SpatialPool = preload("res://scripts/core/spatial_audio_pool.gd")
var _spatial: SpatialPool
var _priority := PackedInt32Array()
var _silent := false
var _sounds: Dictionary = {}
var _takes := {}
var _last_local := {}
var _last_spatial := {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

const MovementAudio = preload("res://scripts/core/audio/movement_audio.gd")
var _movement: MovementAudio
var _beam: AudioStreamPlayer
var _sfx_gain_db: float = 0.0
var _muted: bool = false

func apply_volumes(master: float, sfx: float, muted: bool) -> void:
	_muted = muted
	var m := clampf(master, 0.0, 1.0)
	var s := clampf(sfx, 0.0, 1.0)
	_sfx_gain_db = -80.0 if (muted or s <= 0.001) else linear_to_db(s)
	# Scale after limiting so a crowded firefight still respects the SFX slider.
	for name_id in [SHOT_BUS, MovementAudio.BUS]:
		var bus := AudioServer.get_bus_index(name_id)
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, _sfx_gain_db)
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_mute(0, muted or m <= 0.001)
		AudioServer.set_bus_volume_db(0, -80.0 if m <= 0.001 else linear_to_db(m))

func _ready() -> void:
	_silent = AudioServer.get_driver_name()=="Dummy"
	if not _silent:
		_initialize_playback()

func _limited_bus(bus_name: StringName, ceiling: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = ceiling
		AudioServer.add_bus_effect(index, limiter)
	AudioServer.set_bus_volume_db(index, _sfx_gain_db)

func _initialize_playback() -> void:
	if _spatial: return
	_limited_bus(SHOT_BUS, -10.0)
	_limited_bus(MovementAudio.BUS, -15.0)
	_spatial = SpatialPool.new()
	add_child(_spatial)
	_priority.resize(POOL_SIZE)
	var limited := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:
			limited = true
			break
	if not limited:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.2
		AudioServer.add_bus_effect(0, limiter)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_players.append(p)

	_sounds = SoundBank.new().build(_takes)
	_beam = AudioStreamPlayer.new()
	_beam.stream = _sounds["beam_rise"]
	_beam.bus = SHOT_BUS
	_beam.volume_db = -14.0
	add_child(_beam)
	_movement = MovementAudio.new(_sounds)
	add_child(_movement)

func play_motion(cue: String, point: Vector3, pitch := 1.0, trim_db := 0.0) -> void:
	if _movement and not _muted and _sfx_gain_db > -75.0:
		_movement.play_at(cue, point, pitch, trim_db)

func update_continuous(point: Vector3, sliding: bool, slide_speed: float, aim_gliding: bool, dt: float) -> void:
	if _movement:
		var enabled := not _muted and _sfx_gain_db > -75.0
		_movement.update_loops(point, sliding and enabled, slide_speed, aim_gliding and enabled, dt)

func start_beam() -> void:
	if _beam and not _muted and _sfx_gain_db > -75.0:
		_beam.play()

func stop_beam() -> void:
	if _beam: _beam.stop()

func stop_world() -> void:
	stop_beam()
	for p in _players:
		if p.bus == SHOT_BUS: p.stop()
	if _spatial: _spatial.stop_all()
	if _movement: _movement.stop_all()

func _stream(key: String, last: Dictionary) -> AudioStreamWAV:
	if not _takes.has(key): return _sounds[key]
	var options: Array = _takes[key]
	var prev := int(last.get(key, -1))
	var index := _rng.randi_range(0, options.size() - 1 - int(prev >= 0))
	if prev >= 0 and index >= prev: index += 1
	last[key] = index
	return options[index]

func play_report(sound_name: String, pitch: float) -> void:
	if not SHOT_MIX.has(sound_name):
		play(sound_name, -3.8, pitch) # Bow release retains its charge-dependent pitch.
		return
	_play_voice(sound_name, SHOT_MIX[sound_name].db, pitch, 0.014, SHOT_BUS)

func play_report_at(sound_name: String, point: Vector3, pitch: float) -> void:
	if not SHOT_MIX.has(sound_name):
		play_at(sound_name, point, -10.5, pitch, 2)
		return
	if _silent or _muted or _sfx_gain_db <= -75.0 or not _spatial or not _sounds.has(sound_name): return
	var mix: Dictionary = SHOT_MIX[sound_name]
	var camera := get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_to(point) if camera else 0.0
	if distance >= mix.range_m: return
	# Lose the lockwork before the lower report as the shooter recedes.
	var far := smoothstep(SHOT_UNIT_M, mix.range_m * 0.85, distance)
	var cutoff := lerpf(5500.0, 1850.0, far)
	_spatial.emit_at(_stream(sound_name, _last_spatial), point, mix.db - 4.0, pitch,
		2, SHOT_BUS, mix.range_m, SHOT_UNIT_M, cutoff)

func play_at(sound_name: String, point: Vector3, db: float, pitch := 1.0, priority := 1) -> void:
	if _silent or _muted or _sfx_gain_db <= -75.0 or not _spatial or not _sounds.has(sound_name): return
	_spatial.emit_at(_sounds[sound_name], point, db + _sfx_gain_db, pitch, priority)

func play(sound_name: String, volume_db: float = -4.0, pitch: float = 1.0, jitter: float = 0.035) -> void:
	_play_voice(sound_name, volume_db + _sfx_gain_db, pitch, jitter, &"Master")

func _play_voice(sound_name: String, volume_db: float, pitch: float, jitter: float, bus: StringName) -> void:
	if _muted or _sfx_gain_db <= -75.0 or not _sounds.has(sound_name):
		return
	var priority := 1
	match sound_name:
		"kill_hitmarker","headshot_dink": priority = 3
		"hitmarker","slam_impact": priority = 2
		"brass": priority = 0
	var chosen := -1
	var weakest := priority+1
	for offset in POOL_SIZE:
		var i := (_next_player+offset)%POOL_SIZE
		if not _players[i].playing:
			chosen = i
			break
		if _priority[i] < weakest:
			weakest = _priority[i]
			chosen = i
	if chosen < 0: return
	_priority[chosen] = priority
	_next_player = (chosen+1)%POOL_SIZE
	var p := _players[chosen]
	p.stop()
	p.bus = bus
	p.stream = _stream(sound_name, _last_local)
	p.volume_db = volume_db
	p.pitch_scale = pitch + _rng.randf_range(-jitter, jitter)
	p.play()
