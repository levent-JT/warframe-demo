extends Node

const Chant = preload("res://scripts/world/wind_chant.gd")
const Ambience = preload("res://scripts/core/audio/wind_ambience.gd")
const Movement = preload("res://scripts/core/audio/movement_audio.gd")
const VOICE := "user://wind_chant.ogg"
static var _gust: AudioStreamWAV
var _loop: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _tts := false

func _ready() -> void:
	if AudioServer.get_driver_name() == "Dummy": return
	if not _gust: _gust = Ambience.new().build()
	_loop = _source(_gust, -40.0)
	if FileAccess.file_exists(VOICE):
		var clip := AudioStreamOggVorbis.load_from_file(VOICE)
		if clip:
			clip.loop = false
			_voice = _source(clip, -9.0)

func _source(stream: AudioStream, gain: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = Movement.BUS
	p.stream = stream
	p.volume_db = gain
	add_child(p)
	return p

func call_out(config: ParkourConfig) -> void:
	if not _loop or config.muted: return
	var gain := config.master_volume * config.sfx_volume
	if gain <= 0.001: return
	if _voice:
		_voice.play()
		return
	var voices := DisplayServer.tts_get_voices_for_language("zh")
	if not voices.is_empty():
		_tts = true
		DisplayServer.tts_speak(Chant.CALL, voices[0], roundi(48.0 * gain), 1.12, 1.04)

func mix(age: float, distance: float) -> void:
	if not _loop: return
	if not _loop.playing: _loop.play()
	var envelope := smoothstep(0.0, 1.5, age) * smoothstep(0.0, 1.25, Chant.TOTAL-age)
	var near := 1.0-smoothstep(3.0, 85.0, distance)
	_loop.volume_db = -20.0 + near*5.0 + linear_to_db(maxf(envelope, 0.0001))
	_loop.pitch_scale = 0.88 + 0.11*near + 0.05*sin(age*2.3)

func stop() -> void:
	if _loop: _loop.stop()
	if _voice: _voice.stop()
	if _tts:
		DisplayServer.tts_stop()
		_tts = false

func _exit_tree() -> void:
	stop()
