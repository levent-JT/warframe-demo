class_name TacticalAudio
extends Node

# Layered COD / Titanfall Acoustic Synthesizer (16-bit PCM WAV pool pre-rendered on boot).
# Features 4-layer gunshots (supersonic crack + low-end punch + metallic bolt clack + concrete arena slap-back echo).

const SAMPLE_RATE := 44100
const POOL_SIZE := 24

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

var _slide_player: AudioStreamPlayer
var _glide_player: AudioStreamPlayer

func _ready() -> void:
	# Limit the mix as well as each voice (close hits can coincide with the muzzle transient).
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.2
	AudioServer.add_bus_effect(0, limiter)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_players.append(p)

	_build_sounds()

	_slide_player = AudioStreamPlayer.new()
	_slide_player.stream = _sounds["slide_loop"]
	_slide_player.volume_db = -80.0
	add_child(_slide_player)
	_slide_player.play()

	_glide_player = AudioStreamPlayer.new()
	_glide_player.stream = _sounds["glide_loop"]
	_glide_player.volume_db = -80.0
	add_child(_glide_player)
	_glide_player.play()

func update_continuous(sliding: bool, slide_speed: float, aim_gliding: bool, dt: float) -> void:
	var target_slide_db := -80.0
	if sliding and slide_speed > 3.5:
		var norm: float = clampf((slide_speed - 3.5) / 14.0, 0.0, 1.0)
		target_slide_db = lerpf(-26.0, -10.5, norm)
		_slide_player.pitch_scale = lerpf(0.85, 1.38, norm)
	_slide_player.volume_db = lerpf(_slide_player.volume_db, target_slide_db, minf(1.0, 16.0 * dt))

	var target_glide_db := -20.0 if aim_gliding else -80.0
	_glide_player.volume_db = lerpf(_glide_player.volume_db, target_glide_db, minf(1.0, 12.0 * dt))

func play(sound_name: String, volume_db: float = -4.0, pitch: float = 1.0, jitter: float = 0.035) -> void:
	if not _sounds.has(sound_name):
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _sounds[sound_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch + randf_range(-jitter, jitter)
	p.play()

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var fade := 1.0 if loop else minf(1.0, float(samples.size() - i - 1) / 180.0)
		var v := int(tanh(samples[i] * 1.08) * fade * 30200.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _add_arena_reverb(dry: PackedFloat32Array, tail_sec: float, wet: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var total := dry.size() + int(SAMPLE_RATE * tail_sec)
	out.resize(total)
	for i in dry.size():
		out[i] = dry[i]
	# Filter each early reflection separately, without recirculating previous taps.
	for tap in [Vector2(0.032, 0.40), Vector2(0.073, 0.29), Vector2(0.119, 0.17), Vector2(0.185, 0.09)]:
		var delay := int(tap.x * SAMPLE_RATE)
		var lp := 0.0
		for i in mini(dry.size(), total - delay):
			lp += 0.19 * (dry[i] - lp)
			out[i + delay] += lp * tap.y * wet
	return out

func _report(low: float, sweep: float, decay: float, bite: float, bolt: float, wet: float) -> AudioStreamWAV:
	var dry := PackedFloat32Array()
	dry.resize(int(SAMPLE_RATE * 5.6 / decay))
	var phase := 0.0
	var high := 0.0
	var mid := 0.0
	var bass := 0.0
	for i in dry.size():
		var t := float(i) / SAMPLE_RATE
		var noise := randf_range(-1.0, 1.0)
		high += 0.60 * (noise - high)
		mid += 0.25 * (noise - mid)
		bass += 0.042 * (mid - bass)
		phase += TAU * (low + sweep * exp(-t * decay * 2.7)) / SAMPLE_RATE
		var snap := (high - bass) * bite * exp(-t * 171.0)
		var pressure := (sin(phase) * 0.57 + sin(phase * 1.91) * 0.14 + bass * 1.4) * exp(-t * decay)
		var blast := (mid - bass) * 0.96 * exp(-t * decay * 1.27)
		var steel := 0.0
		if t > bolt:
			var u := t - bolt
			steel = (sin(10760.0 * u) * 0.12 + sin(17510.0 * u) * 0.06 + high * 0.31) * exp(-u * 99.0)
		dry[i] = (snap + pressure + blast + steel) * minf(1.0, t * 4200.0)
	return _make_wav(_add_arena_reverb(dry, 0.20, wet))

func _resonance(freq: float, decay: float, grit: float, bounce: float = 0.0) -> AudioStreamWAV:
	var data := PackedFloat32Array()
	data.resize(int((5.0 / decay + bounce) * SAMPLE_RATE))
	var noise := 0.0
	for i in data.size():
		var t := float(i) / SAMPLE_RATE
		noise += 0.48 * (randf_range(-1.0, 1.0) - noise)
		var a := TAU * freq * t
		var ring := sin(a) * 0.30 + sin(a * 1.53) * 0.17 + sin(a * 2.34) * 0.08
		data[i] = ring * exp(-decay * t) + grit * noise * exp(-180.0 * t)
		if bounce > 0.0 and t > bounce:
			var u := t - bounce
			data[i] += sin(TAU * freq * 1.21 * u) * 0.22 * exp(-decay * u)
	return _make_wav(data)

func _build_sounds() -> void:
	# 1. Bullet Jump
	var bj := PackedFloat32Array()
	var bj_n := int(SAMPLE_RATE * 0.36)
	bj.resize(bj_n)
	var lp := 0.0; var p1 := 0.0; var p2 := 0.0
	for i in bj_n:
		var t := float(i) / SAMPLE_RATE
		var prog := t / 0.36
		var env := pow(1.0 - prog, 1.8)
		p1 += TAU * lerpf(160.0, 36.0, minf(1.0, t * 4.6)) / SAMPLE_RATE
		p2 += TAU * lerpf(430.0, 940.0, minf(1.0, t * 6.0)) / SAMPLE_RATE
		var noise := randf_range(-1.0, 1.0)
		lp += lerpf(0.08, 0.46, sin(minf(1.0, prog * 2.2) * PI)) * (noise - lp)
		bj[i] = sin(p1) * 0.68 * pow(1.0 - minf(1.0, t / 0.24), 1.5) + (noise - lp) * 0.44 * env + sin(p2) * 0.14 * pow(1.0 - minf(1.0, t / 0.18), 2.0)
	_sounds["bullet_jump"] = _make_wav(bj)

	# 2. Parkour Foley
	_sounds["jump"] = _synth_chirp(0.14, 155.0, 310.0, 0.28, 0.20)
	_sounds["double_jump"] = _synth_chirp(0.16, 250.0, 580.0, 0.36, 0.28)
	_sounds["roll"] = _synth_whoosh(0.24, 0.34, 0.06, 0.50)
	_sounds["slide_start"] = _synth_whoosh(0.18, 0.42, 0.14, 0.42)
	_sounds["wall_latch"] = _synth_chirp(0.08, 680.0, 260.0, 0.36, 0.10)
	_sounds["footstep"] = _synth_impact(0.07, 120.0, 48.0, 0.26)
	_sounds["land_soft"] = _synth_impact(0.10, 95.0, 36.0, 0.45)
	_sounds["land_hard"] = _synth_impact(0.26, 125.0, 26.0, 0.85)

	# Wall Hop
	var wh := PackedFloat32Array(); var wh_n := int(SAMPLE_RATE * 0.12); wh.resize(wh_n)
	var wh_p := 0.0
	for i in wh_n:
		var t := float(i) / SAMPLE_RATE
		var env := pow(1.0 - t / 0.12, 2.2)
		wh_p += TAU * lerpf(380.0, 125.0, t / 0.12) / SAMPLE_RATE
		wh[i] = ((1.0 if sin(wh_p) >= 0.0 else -1.0) * 0.28 + randf_range(-1.0, 1.0) * 0.36) * env
	_sounds["wall_hop"] = _make_wav(wh)

	# Melee Swings & Ground Slam
	_sounds["melee_swing"] = _synth_blade(0.16, 1620.0, 420.0, 0.54)
	_sounds["melee_spin"] = _synth_blade(0.26, 2150.0, 380.0, 0.70)
	_sounds["slam_impact"] = _make_wav(_add_arena_reverb(_synth_impact_raw(0.36, 150.0, 22.0, 0.98), 0.30, 0.42))

	# ==========================================================================
	# LAYERED AAA GUNSHOTS (Supersonic Crack + Sub Body + Bolt Clack + Concrete Echo!)
	# ==========================================================================

	_sounds["rifle_shot"] = _report(64.0, 206.0, 25.0, 1.15, 0.021, 0.41)
	_sounds["shotgun_shot"] = _report(42.0, 126.0, 13.0, 1.28, 0.040, 0.58)
	_sounds["smg_shot"] = _report(88.0, 226.0, 43.0, 0.86, 0.014, 0.24)
	_sounds["brass"] = _resonance(2430.0, 37.0, 0.38, 0.066)
	# Mechanical Foley
	_sounds["pump_rack"] = _synth_mechanical_double(0.32, 690.0, 1240.0)
	_sounds["reload_out"] = _synth_chirp(0.09, 580.0, 290.0, 0.28, 0.18)
	_sounds["reload_in"] = _synth_chirp(0.10, 320.0, 760.0, 0.34, 0.22)
	_sounds["reload_bolt"] = _synth_mechanical_double(0.16, 1180.0, 1650.0)
	_sounds["weapon_swap"] = _synth_whoosh(0.11, 0.38, 0.12, 0.28)
	_sounds["dry_fire"] = _synth_chirp(0.035, 1900.0, 900.0, 0.25, 0.15)

	# Material Bullet Impacts
	_sounds["impact_concrete"] = _synth_impact(0.14, 470.0, 82.0, 0.66)
	_sounds["impact_metal"] = _resonance(1070.0, 30.0, 0.86)
	_sounds["hitmarker"] = _resonance(1450.0, 78.0, 0.55)
	_sounds["cancel_click"] = _synth_chirp(0.042, 980.0, 1520.0, 0.20, 0.0)
	_sounds["headshot_dink"] = _resonance(1980.0, 26.0, 0.69)
	_sounds["kill_hitmarker"] = _resonance(770.0, 24.0, 0.48, 0.057)

	# Continuous loops
	var sl := PackedFloat32Array(); sl.resize(SAMPLE_RATE)
	var f1 := 0.0; var f2 := 0.0
	for i in SAMPLE_RATE:
		var r := randf_range(-1.0, 1.0)
		f1 += 0.24 * (r - f1); f2 += 0.06 * (f1 - f2)
		sl[i] = (f1 - f2) * 0.75
	_sounds["slide_loop"] = _make_wav(sl, true)

	var gl := PackedFloat32Array(); var gl_n := int(SAMPLE_RATE * 0.5); gl.resize(gl_n)
	for i in gl_n:
		var t := float(i) / SAMPLE_RATE
		gl[i] = sin(TAU * 144.0 * t) * 0.35 + sin(TAU * 288.0 * t) * 0.14
	_sounds["glide_loop"] = _make_wav(gl, true)

func _synth_mechanical_double(dur: float, f1: float, f2: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var mid := int(n * 0.48)
	for i in n:
		var local := i if i < mid else (i - mid)
		var lt := float(local) / SAMPLE_RATE
		var freq := f1 if i < mid else f2
		arr[i] = (sin(TAU * freq * lt) * 0.36 + randf_range(-1.0, 1.0) * 0.48) * exp(-lt * 46.0) * 0.75
	return _make_wav(arr)

func _synth_chirp(dur: float, f0: float, f1: float, tone_amp: float, noise_amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var p := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE; var prog := t / dur
		p += TAU * lerpf(f0, f1, prog) / SAMPLE_RATE
		arr[i] = (sin(p) * tone_amp + randf_range(-1.0, 1.0) * noise_amp) * pow(1.0 - prog, 1.9)
	return _make_wav(arr)

func _synth_whoosh(dur: float, start_cut: float, end_cut: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		var env := sin(minf(1.0, prog * 1.4) * PI * 0.5) * pow(1.0 - prog, 1.5)
		var raw := randf_range(-1.0, 1.0)
		lp += lerpf(start_cut, end_cut, prog) * (raw - lp)
		arr[i] = (raw - lp * 0.65) * env * amp
	return _make_wav(arr)

func _synth_impact_raw(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var p := 0.0; var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		p += TAU * lerpf(f0, f1, minf(1.0, prog * 2.2)) / SAMPLE_RATE
		var raw := randf_range(-1.0, 1.0)
		lp += lerpf(0.45, 0.05, prog) * (raw - lp)
		arr[i] = (sin(p) * 0.72 + lp * 0.65) * pow(1.0 - prog, 2.0) * amp
	return arr

func _synth_impact(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	return _make_wav(_synth_impact_raw(dur, f0, f1, amp))

func _synth_blade(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var p := 0.0; var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		var env := sin(minf(1.0, prog * 2.5) * PI * 0.5) * pow(1.0 - prog, 1.6)
		p += TAU * lerpf(f0, f1, prog) / SAMPLE_RATE
		var raw := randf_range(-1.0, 1.0)
		lp += lerpf(0.38, 0.08, prog) * (raw - lp)
		arr[i] = ((raw - lp) * 0.72 + sin(p) * 0.25) * env * amp
	return _make_wav(arr)
