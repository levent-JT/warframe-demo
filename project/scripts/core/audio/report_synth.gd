extends "res://scripts/core/audio/audio_synth.gd"

# Frequencies are before the weapon's playback pitch. Lighter actions cycle
# early; break action and bolt action guns have no automatic return stroke.
const PROFILES := {
	"rifle_shot":        { "hz": 106, "decay": 25, "crack": 1.08, "body": 0.95, "lock_ms": 19, "steel": 1810, "wet": 0.28 },
	"ak_shot":           { "hz":  96, "decay": 22, "crack": 0.83, "body": 1.06, "lock_ms": 26, "steel": 1210, "wet": 0.33 },
	"marksman_shot":     { "hz": 134, "decay": 24, "crack": 1.13, "body": 0.86, "lock_ms": 38, "steel": 2430, "wet": 0.36 },
	"lever_shot":        { "hz":  87, "decay": 23, "crack": 0.95, "body": 0.94, "lock_ms": 23, "steel": 1520, "wet": 0.34 },
	"smg_shot":          { "hz": 159, "decay": 43, "crack": 0.75, "body": 0.84, "lock_ms": 12, "steel": 1910, "wet": 0.18 },
	"pistol_shot":       { "hz": 144, "decay": 38, "crack": 0.74, "body": 0.82, "lock_ms": 16, "steel": 1570, "wet": 0.19 },
	"smart_shot":        { "hz": 179, "decay": 44, "crack": 0.65, "body": 0.81, "lock_ms": 19, "steel": 2180, "wet": 0.20 },
	"burst_pistol_shot": { "hz": 117, "decay": 40, "crack": 0.84, "body": 0.88, "lock_ms": 14, "steel": 1350, "wet": 0.16 },
	"heavy_pistol_shot": { "hz":  79, "decay": 22, "crack": 0.95, "body": 1.03, "lock_ms": 31, "steel":  960, "wet": 0.30 },
	"double_shot":       { "hz":  69, "decay": 16, "crack": 0.79, "body": 1.02, "lock_ms":  0, "steel":  810, "wet": 0.34 },
	"auto_shot":         { "hz":  87, "decay": 25, "crack": 0.89, "body": 1.03, "lock_ms": 43, "steel": 1070, "wet": 0.26 },
	"shotgun_shot":      { "hz": 111, "decay": 13, "crack": 1.14, "body": 0.96, "lock_ms":  0, "steel": 2300, "wet": 0.43 },
	"anti_materiel":     { "hz":  93, "decay": 14, "crack": 1.04, "body": 1.12, "lock_ms": 53, "steel": 1020, "wet": 0.39 },
	"flux_pulse":        { "hz":  87, "decay": 18, "crack": 0.71, "body": 0.92, "lock_ms":  0, "steel":  640, "wet": 0.30 },
}

# Extra takes for cyclic fire use their own noise source. Only the startup
# synth touches PCM. Playback selects a cached take without repeating it.
const CYCLIC := ["rifle_shot", "ak_shot", "smg_shot", "pistol_shot", "burst_pistol_shot",
	"lever_shot", "double_shot", "auto_shot"]

func complete(sounds: Dictionary, takes: Dictionary) -> void:
	for key: String in PROFILES:
		if not sounds.has(key):
			sounds[key] = render(key, _rng)
		if key in CYCLIC:
			takes[key] = [sounds[key], render(key, _rng, -1.0), render(key, _rng, 1.0)]

func render(key: String, noise: RandomNumberGenerator, variation := 0.0) -> AudioStreamWAV:
	var profile: Dictionary = PROFILES[key]
	var decay := float(profile.decay)
	var hz := float(profile.hz) * (1.0 + 0.026 * variation)
	var crack := float(profile.crack) * (1.0 - 0.052 * variation)
	var body := float(profile.body)
	var wide := key == "double_shot" or key == "auto_shot"
	var energy := key == "flux_pulse" or key == "smart_shot"
	var dry := PackedFloat32Array()
	dry.resize(int(SAMPLE_RATE * 5.6 / decay))
	var air := 0.0
	var bark := 0.0
	var chest := 0.0
	var sub := 0.0
	var ring := 0.0
	var sweep := 0.0
	var attack_time := 0.00034 if not wide else 0.00068
	var release := 109.0 if wide else 192.0
	var color := clampf(crack * 0.61, 0.4, 0.72)
	var pitch_drop := 0.46 if not energy else (5.2 if key == "flux_pulse" else 1.35)
	var wave := 0.0
	var scatter := 0.0
	var decay_air := 6.0 + decay * 0.34
	for i in dry.size():
		var t := float(i) / SAMPLE_RATE
		# Keep the same number of RNG draws in the original bank slots.
		var raw := noise.randf_range(-1.0, 1.0)
		air += color * (raw - air)
		bark += 0.21 * (air - bark)
		chest += 0.058 * (bark - chest)
		sub += 0.011 * (chest - sub)
		var envelope := exp(-t * decay)
		ring += TAU * hz * (1.0 + pitch_drop * exp(-t * decay * 2.9)) / SAMPLE_RATE
		# Brief pressure front, turbulent midrange and a damped low resonance.
		var front := (1.0 - 1070.0 * t) * exp(-940.0 * t)
		var snap := (0.72 * front + (air - bark) * 1.52) * crack * exp(-release * t)
		var blast := (bark - chest) * 1.58 * exp(-t * decay * 1.18)
		var thump := (sin(ring) * 0.48 + 2.36 * (chest - sub) + 0.92 * sub) * envelope
		if energy:
			sweep += TAU * (390.0 + 1650.0 * envelope * envelope) / SAMPLE_RATE
			blast = 0.58 * blast + sin(sweep) * envelope * 0.34
		# Low-mid diffuse wash blooms behind the sharp pressure front.
		wave += 0.17 * (bark - wave)
		scatter += 0.03 * (wave - scatter)
		var wash := (wave - scatter) * 1.15 * smoothstep(0.008, 0.041, t) * exp(-t * decay_air)
		dry[i] = (snap + body * (thump + blast + wash)) * smoothstep(0.0, attack_time, t)

	# Ring of the breech, then the short metal-on-metal action and return.
	# The AWP bolt and Sybaris lever are timed by the existing weapon events.
	var steel := float(profile.steel)
	var lock := float(profile.lock_ms) / 1000.0
	_clack(dry, 0.0018, steel, 0.14, 205.0)
	if lock > 0.0:
		_clack(dry, lock + variation * 0.001, steel * 0.73, 0.29, 142.0)
		if key != "lever_shot":
			_clack(dry, 2.25 * lock - variation * 0.0015, steel, 0.215, 170.0)
	if key == "lever_shot":
		_clack(dry, 0.017, steel * 1.09, 0.19, 24.0)
	elif key == "marksman_shot":
		_clack(dry, 0.023, steel * 1.13, 0.13, 43.0)
	elif key == "smart_shot":
		_clack(dry, 0.011, steel * 0.57, 0.17, 38.0)
	for i in 320:
		dry[-1-i] *= smoothstep(0.0, 320.0, float(i))
	return make_wav(_reflections(dry, float(profile.wet), variation))

# A hard near return and a wider group of softer, scattered reflections.
# Shorter automatic reports have less late energy to keep bursts legible.
func _reflections(dry: PackedFloat32Array, wet: float, variation: float) -> PackedFloat32Array:
	var output := dry.duplicate()
	output.resize(dry.size() + int(0.225 * SAMPLE_RATE))
	var first := int((0.019 + variation * 0.0008) * SAMPLE_RATE)
	var side := int((0.047 - variation * 0.0013) * SAMPLE_RATE)
	var back := int((0.082 + variation * 0.0019) * SAMPLE_RATE)
	var late := int((0.121 - variation * 0.0031) * SAMPLE_RATE)
	var far := int((0.203 + variation * 0.0047) * SAMPLE_RATE)
	var wall := 0.0
	var distant := 0.0
	for i in dry.size():
		wall += 0.28 * (dry[i] - wall)
		distant += 0.12 * (wall - distant)
		output[i + first] += wall * wet * 0.79
		output[i + side] -= wall * wet * 0.63
		output[i + back] += distant * wet * 0.57
		output[i + late] -= distant * wet * 0.39
		output[i + far] += distant * wet * 0.21
	return output

func _clack(samples: PackedFloat32Array, delay: float, hz: float, gain: float, damping: float) -> void:
	var start := roundi(delay * SAMPLE_RATE)
	var span := mini(samples.size() - start, int(5.0 * SAMPLE_RATE / damping))
	for i in span:
		var t := float(i) / SAMPLE_RATE
		var phase := TAU * hz * t
		var ring := sin(phase) + 0.43 * sin(phase * 1.73) + 0.29 * sin(phase * 2.51)
		var click := _rng.randf_range(-1.0, 1.0) * exp(-t * 590.0)
		samples[start+i] += (0.68 * ring + 0.8 * click) * gain * exp(-t * damping) * smoothstep(0.0, 0.00025, t)
