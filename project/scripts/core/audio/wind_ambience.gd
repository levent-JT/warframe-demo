extends "res://scripts/core/audio/audio_synth.gd"

# Band-limited gusts with a crossfaded loop. No samples or synthesis on server.
func build() -> AudioStreamWAV:
	const LENGTH := 2 * SAMPLE_RATE
	const BLEND := 4096
	var samples := PackedFloat32Array()
	samples.resize(LENGTH)
	var low := 0.0
	var mid := 0.0
	var high := 0.0
	var floor_noise := 0.0
	for i in LENGTH + BLEND:
		var f := TAU * float(i) / LENGTH
		var noise := _rng.randf_range(-1.0, 1.0)
		high += (0.24 + 0.075 * sin(3.0 * f)) * (noise - high)
		mid += (0.058 + 0.02 * sin(2.0 * f)) * (high - mid)
		low += 0.022 * (mid - low)
		floor_noise += 0.006 * (low - floor_noise)
		var air := (low-floor_noise)*2.2 + (mid-low)*0.94 + (high-mid)*0.18
		var sample := air * (0.85 + 0.09 * cos(f) + 0.06 * sin(4.0 * f))
		if i < LENGTH:
			samples[i] = sample
		else:
			var j := i-LENGTH
			samples[j] = lerpf(sample, samples[j], smoothstep(0.0, BLEND, j))
	return make_wav(samples, true)
