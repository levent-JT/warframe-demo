class_name TacticalAudio
extends Node

var _rng := RandomNumberGenerator.new()

# Max distance is measured from the listener to the muzzle. Gameplay ranges are independent.
const SHOT_BUS := &"Gunshots"
const SHOT_UNIT_M := 8.0
const SHOT_MIX := {
	"pistol_shot":       {"db": -11.0, "range_m": 45.0},
	"heavy_pistol_shot": {"db": -10.5, "range_m": 55.0},
	"smg_shot":          {"db": -11.5, "range_m": 50.0},
	"rifle_shot":        {"db": -10.0, "range_m": 68.0},
	"shotgun_shot":      {"db": -11.5, "range_m": 80.0}, # Heavy sniper report
}

const SoundBank = preload("res://scripts/core/audio/tactical_sound_bank.gd")
const SAMPLE_RATE = SoundBank.SAMPLE_RATE
const POOL_SIZE := 24

const SpatialPool = preload("res://scripts/core/spatial_audio_pool.gd")
var _spatial: SpatialPool
var _priority := PackedInt32Array()
var _silent := false
var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

var _slide_player: AudioStreamPlayer
var _glide_player: AudioStreamPlayer
var _sfx_gain_db: float = 0.0
var _muted: bool = false

func apply_volumes(master: float, sfx: float, muted: bool) -> void:
	_muted = muted
	var m := clampf(master, 0.0, 1.0)
	var s := clampf(sfx, 0.0, 1.0)
	_sfx_gain_db = -80.0 if (muted or s <= 0.001) else linear_to_db(s)
	# Scale after limiting so a crowded firefight still respects the SFX slider.
	var shots := AudioServer.get_bus_index(SHOT_BUS)
	if shots >= 0:
		AudioServer.set_bus_volume_db(shots, _sfx_gain_db)
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_mute(0, muted or m <= 0.001)
		AudioServer.set_bus_volume_db(0, -80.0 if m <= 0.001 else linear_to_db(m))

func _ready() -> void:
	_silent = AudioServer.get_driver_name()=="Dummy"
	if not _silent:
		_initialize_playback()

func _initialize_playback() -> void:
	if _spatial: return
	var shots := AudioServer.get_bus_index(SHOT_BUS)
	if shots < 0:
		AudioServer.add_bus()
		shots = AudioServer.bus_count - 1
		AudioServer.set_bus_name(shots, SHOT_BUS)
		AudioServer.set_bus_send(shots, &"Master")
		var shot_limiter := AudioEffectHardLimiter.new()
		shot_limiter.ceiling_db = -10.0
		AudioServer.add_bus_effect(shots, shot_limiter)
	AudioServer.set_bus_volume_db(shots, _sfx_gain_db)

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

	_sounds = SoundBank.new().build()

	_slide_player = AudioStreamPlayer.new()
	_slide_player.stream = _sounds["slide_loop"]
	_slide_player.volume_db = -80.0
	add_child(_slide_player)

	_glide_player = AudioStreamPlayer.new()
	_glide_player.stream = _sounds["glide_loop"]
	_glide_player.volume_db = -80.0
	add_child(_glide_player)

func update_continuous(sliding: bool, slide_speed: float, aim_gliding: bool, dt: float) -> void:
	if _silent:
		return
	var target_slide_db := -80.0
	if sliding and slide_speed > 3.5 and not _muted:
		var norm: float = clampf((slide_speed - 3.5) / 14.0, 0.0, 1.0)
		target_slide_db = lerpf(-26.0, -10.5, norm) + _sfx_gain_db
		_slide_player.pitch_scale = lerpf(0.85, 1.38, norm)
	_slide_player.volume_db = lerpf(_slide_player.volume_db, target_slide_db, minf(1.0, 16.0 * dt))

	var target_glide_db := (-20.0 + _sfx_gain_db) if (aim_gliding and not _muted) else -80.0
	_glide_player.volume_db = lerpf(_glide_player.volume_db, target_glide_db, minf(1.0, 12.0 * dt))

	_toggle_loop(_slide_player)
	_toggle_loop(_glide_player)

func _toggle_loop(voice: AudioStreamPlayer) -> void:
	var needed := voice.volume_db > -76.0
	if needed != voice.playing:
		voice.playing = needed

func stop_world() -> void:
	if _spatial: _spatial.stop_all()

func play_report(sound_name: String, pitch: float) -> void:
	if not SHOT_MIX.has(sound_name):
		play(sound_name, -3.8, pitch) # Bow release retains its charge-dependent pitch.
		return
	_play_voice(sound_name, SHOT_MIX[sound_name].db, pitch, 0.022, SHOT_BUS)

func play_report_at(sound_name: String, point: Vector3, pitch: float) -> void:
	if not SHOT_MIX.has(sound_name):
		play_at(sound_name, point, -10.5, pitch, 2)
		return
	if _silent or _muted or _sfx_gain_db <= -75.0 or not _spatial or not _sounds.has(sound_name): return
	var mix: Dictionary = SHOT_MIX[sound_name]
	_spatial.emit_at(_sounds[sound_name], point, mix.db - 4.0, pitch, 2, SHOT_BUS, mix.range_m, SHOT_UNIT_M)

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
		"brass","footstep": priority = 0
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
	p.stream = _sounds[sound_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch + _rng.randf_range(-jitter, jitter)
	p.play()
