extends "res://scripts/core/spatial_audio_pool.gd"

# Separate voices keep simultaneous footsteps from displacing weapon reports.
const BUS := &"Movement"
const MIX := {
	"step_light":   {"sample": "footstep", "db": -13.0, "range_m": 10.0},
	"step_run":     {"sample": "footstep", "db": -9.0, "range_m": 16.0},
	"step_sprint":  {"sample": "footstep", "db": -7.0, "range_m": 22.0},
	"jump":         {"db": -8.0, "range_m": 12.0},
	"double_jump":  {"db": -8.0, "range_m": 18.0},
	"bullet_jump":  {"db": -10.0, "range_m": 32.0},
	"wall_hop":     {"db": -8.0, "range_m": 16.0},
	"wall_latch":   {"db": -10.0, "range_m": 8.0},
	"mantle":       {"db": -9.0, "range_m": 10.0},
	"roll":         {"db": -4.5, "range_m": 16.0},
	"slide_start":  {"db": -4.5, "range_m": 20.0},
	"air_slide":    {"sample": "slide_start", "db": -7.0, "range_m": 14.0},
	"land_soft":    {"db": -11.0, "range_m": 12.0},
	"land_hard":    {"db": -11.0, "range_m": 26.0},
	"slide_loop":   {"db": -12.0, "range_m": 16.0},
	"glide_loop":   {"db": -20.0, "range_m": 10.0},
}
const UNIT_M := 5.0
var _bank: Dictionary
var _rng := RandomNumberGenerator.new()
var _slide: AudioStreamPlayer3D
var _glide: AudioStreamPlayer3D

func _init(bank: Dictionary) -> void:
	_bank = bank

func _ready() -> void:
	super._ready()
	_slide = _loop("slide_loop")
	_glide = _loop("glide_loop")

func _loop(cue: String) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.bus = BUS
	voice.unit_size = UNIT_M
	voice.max_distance = MIX[cue].range_m
	voice.stream = _bank[cue]
	voice.volume_db = -80.0
	add_child(voice)
	return voice

func play_at(cue: String, point: Vector3, pitch: float, trim_db: float) -> void:
	var mix: Dictionary = MIX[cue]
	var radius: float = mix.range_m
	# A distant crowd should never steal a nearby contact from the pool.
	var camera := get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(point) >= radius * radius:
		return
	var sample: String = mix.get("sample", cue)
	var step := sample == "footstep"
	var spread := 0.065 if step else 0.035
	var rate := pitch + _rng.randf_range(-spread, spread)
	emit_at(_bank[sample], point, mix.db + trim_db, rate, 0 if step else 1, BUS, radius, UNIT_M)

func update_loops(point: Vector3, sliding: bool, speed: float, gliding: bool, dt: float) -> void:
	var intensity := clampf((speed - 3.5) / 14.0, 0.0, 1.0)
	var slide_db := lerpf(-26.0, MIX.slide_loop.db, intensity) if sliding and speed > 3.5 else -80.0
	_slide.pitch_scale = lerpf(0.85, 1.38, intensity)
	_fade(_slide, point, slide_db, 16.0 * dt)
	_fade(_glide, point + Vector3.UP, MIX.glide_loop.db if gliding else -80.0, 12.0 * dt)

func _fade(voice: AudioStreamPlayer3D, point: Vector3, target: float, weight: float) -> void:
	voice.volume_db = lerpf(voice.volume_db, target, minf(1.0, weight))
	var needed := voice.volume_db > -76.0
	if needed:
		voice.global_position = point
		voice.max_db = voice.volume_db
	if needed != voice.playing:
		voice.playing = needed

func stop_all() -> void:
	super.stop_all()
	for voice in [_slide, _glide]:
		voice.stop()
		voice.volume_db = -80.0
