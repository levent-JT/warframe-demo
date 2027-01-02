extends Node

const SIZE := 16
var _voices: Array[AudioStreamPlayer3D] = []
var _priority := PackedInt32Array()
var _next := 0

func _ready() -> void:
	_priority.resize(SIZE)
	for i in SIZE:
		var voice := AudioStreamPlayer3D.new()
		add_child(voice)
		_voices.append(voice)

func stop_all() -> void:
	for voice in _voices: voice.stop()

func emit_at(stream: AudioStream, point: Vector3, db: float, pitch: float, priority: int,
		bus := &"Master", range_m := 68.0, unit_m := 6.0, cutoff_hz := 5000.0) -> void:
	var chosen := -1
	var weakest := priority+1
	for offset in SIZE:
		var i := (_next+offset)%SIZE
		if not _voices[i].playing:
			chosen = i
			break
		if _priority[i] < weakest:
			weakest = _priority[i]
			chosen = i
	if chosen < 0: return
	_priority[chosen] = priority
	_next = (chosen+1)%SIZE
	var voice := _voices[chosen]
	voice.stop()
	# Reused voices alternate between impacts and gunshots. No near-field gain boost.
	voice.bus = bus
	voice.max_distance = range_m
	voice.unit_size = unit_m
	voice.attenuation_filter_cutoff_hz = cutoff_hz
	voice.max_db = minf(-4.0, db)
	voice.global_position = point
	voice.stream = stream
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()
