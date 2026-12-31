extends RefCounted

const SAMPLE_RATE := 44100
const SYNTH_SEED := 0x574152
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = SYNTH_SEED

func make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var fade := 1.0 if loop else minf(1.0, float(samples.size() - i - 1) / 180.0)
		var v := int(tanh((samples[i] if is_finite(samples[i]) else 0.0) * 1.08) * fade * 30200.0)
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
		var noise := _rng.randf_range(-1.0, 1.0)
		high += 0.60 * (noise - high)
		mid += 0.25 * (noise - mid)
		bass += 0.042 * (mid - bass)
		phase += TAU * (low + sweep * exp(-t * decay * 2.7)) / SAMPLE_RATE
		# Keep the midrange attack without the full noise spike at the muzzle.
		var snap := (lerpf(mid, high, 0.55) - bass) * bite * exp(-t * 171.0)
		var pressure := (sin(phase) * 0.57 + sin(phase * 1.91) * 0.14 + bass * 1.4) * exp(-t * decay)
		var blast := (mid - bass) * 0.96 * exp(-t * decay * 1.27)
		var steel := 0.0
		if t > bolt:
			var u := t - bolt
			steel = (sin(10760.0 * u) * 0.12 + sin(17510.0 * u) * 0.06 + mid * 0.23) * exp(-u * 99.0)
		dry[i] = (snap + pressure + blast + steel) * smoothstep(0.0, 0.0009, t)
	return make_wav(_add_arena_reverb(dry, 0.20, wet))

func _resonance(freq: float, decay: float, grit: float, bounce: float = 0.0) -> AudioStreamWAV:
	var data := PackedFloat32Array()
	data.resize(int((5.0 / decay + bounce) * SAMPLE_RATE))
	var noise := 0.0
	for i in data.size():
		var t := float(i) / SAMPLE_RATE
		noise += 0.48 * (_rng.randf_range(-1.0, 1.0) - noise)
		var a := TAU * freq * t
		var ring := sin(a) * 0.30 + sin(a * 1.53) * 0.17 + sin(a * 2.34) * 0.08
		data[i] = ring * exp(-decay * t) + grit * noise * exp(-180.0 * t)
		if bounce > 0.0 and t > bounce:
			var u := t - bounce
			data[i] += sin(TAU * freq * 1.21 * u) * 0.22 * exp(-decay * u)
	return make_wav(data)

func _synth_mechanical_double(dur: float, f1: float, f2: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var mid := int(n * 0.48)
	for i in n:
		var local := i if i < mid else (i - mid)
		var lt := float(local) / SAMPLE_RATE
		var freq := f1 if i < mid else f2
		arr[i] = (sin(TAU * freq * lt) * 0.36 + _rng.randf_range(-1.0, 1.0) * 0.48) * exp(-lt * 46.0) * 0.75
	return make_wav(arr)

func _synth_chirp(dur: float, f0: float, f1: float, tone_amp: float, noise_amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var p := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE; var prog := t / dur
		p += TAU * lerpf(f0, f1, prog) / SAMPLE_RATE
		arr[i] = (sin(p) * tone_amp + _rng.randf_range(-1.0, 1.0) * noise_amp) * pow(1.0 - prog, 1.9)
	return make_wav(arr)

func _synth_whoosh(dur: float, start_cut: float, end_cut: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		var env := sin(minf(1.0, prog * 1.4) * PI * 0.5) * pow(1.0 - prog, 1.5)
		var raw := _rng.randf_range(-1.0, 1.0)
		lp += lerpf(start_cut, end_cut, prog) * (raw - lp)
		arr[i] = (raw - lp * 0.65) * env * amp
	return make_wav(arr)

func _synth_impact_raw(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var p := 0.0; var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		p += TAU * lerpf(f0, f1, minf(1.0, prog * 2.2)) / SAMPLE_RATE
		var raw := _rng.randf_range(-1.0, 1.0)
		lp += lerpf(0.45, 0.05, prog) * (raw - lp)
		arr[i] = (sin(p) * 0.72 + lp * 0.65) * pow(1.0 - prog, 2.0) * amp
	return arr

func _synth_impact(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	return make_wav(_synth_impact_raw(dur, f0, f1, amp))

func _synth_blade(dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur); var arr := PackedFloat32Array(); arr.resize(n)
	var p := 0.0; var lp := 0.0
	for i in n:
		var prog := float(i) / float(n)
		var env := sin(minf(1.0, prog * 2.5) * PI * 0.5) * pow(1.0 - prog, 1.6)
		p += TAU * lerpf(f0, f1, prog) / SAMPLE_RATE
		var raw := _rng.randf_range(-1.0, 1.0)
		lp += lerpf(0.38, 0.08, prog) * (raw - lp)
		arr[i] = ((raw - lp) * 0.72 + sin(p) * 0.25) * env * amp
	return make_wav(arr)
