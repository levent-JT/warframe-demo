extends "res://scripts/core/audio/audio_synth.gd"

# Independent of the scene tree and the selected audio driver.
func build() -> Dictionary:
	_rng.seed = SYNTH_SEED
	var sounds := {}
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
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += lerpf(0.08, 0.46, sin(minf(1.0, prog * 2.2) * PI)) * (noise - lp)
		bj[i] = sin(p1) * 0.68 * pow(1.0 - minf(1.0, t / 0.24), 1.5) + (noise - lp) * 0.44 * env + sin(p2) * 0.14 * pow(1.0 - minf(1.0, t / 0.18), 2.0)
	sounds["bullet_jump"] = make_wav(bj)

	# 2. Parkour Foley
	sounds["jump"] = _synth_chirp(0.14, 155.0, 310.0, 0.28, 0.20)
	sounds["double_jump"] = _synth_chirp(0.16, 250.0, 580.0, 0.36, 0.28)
	sounds["roll"] = _synth_whoosh(0.24, 0.34, 0.06, 0.50)
	sounds["slide_start"] = _synth_whoosh(0.18, 0.42, 0.14, 0.42)
	sounds["wall_latch"] = _synth_chirp(0.08, 680.0, 260.0, 0.36, 0.10)
	sounds["mantle"] = _synth_chirp(0.11, 180.0, 460.0, 0.30, 0.24)
	var heel := _synth_impact_raw(0.07, 120.0, 48.0, 0.26)
	sounds["land_soft"] = _synth_impact(0.10, 95.0, 36.0, 0.45)
	sounds["land_hard"] = _synth_impact(0.26, 125.0, 26.0, 0.85)

	# Wall Hop
	var wh := PackedFloat32Array(); var wh_n := int(SAMPLE_RATE * 0.12); wh.resize(wh_n)
	var wh_p := 0.0
	for i in wh_n:
		var t := float(i) / SAMPLE_RATE
		var env := pow(1.0 - t / 0.12, 2.2)
		wh_p += TAU * lerpf(380.0, 125.0, t / 0.12) / SAMPLE_RATE
		wh[i] = ((1.0 if sin(wh_p) >= 0.0 else -1.0) * 0.28 + _rng.randf_range(-1.0, 1.0) * 0.36) * env
	sounds["wall_hop"] = make_wav(wh)

	# Melee Swings & Ground Slam
	sounds["melee_swing"] = _synth_blade(0.16, 1620.0, 420.0, 0.54)
	sounds["melee_spin"] = _synth_blade(0.26, 2150.0, 380.0, 0.70)
	sounds["slam_impact"] = make_wav(_add_arena_reverb(_synth_impact_raw(0.36, 150.0, 22.0, 0.98), 0.30, 0.42))

	# ==========================================================================
	# LAYERED AAA GUNSHOTS (Supersonic Crack + Sub Body + Bolt Clack + Concrete Echo!)
	# ==========================================================================

	sounds["rifle_shot"] = _report(64.0, 206.0, 25.0, 1.15, 0.021, 0.26)
	sounds["shotgun_shot"] = _report(42.0, 126.0, 13.0, 1.28, 0.040, 0.36)
	sounds["smg_shot"] = _report(88.0, 226.0, 43.0, 0.86, 0.014, 0.14)
	sounds["brass"] = _resonance(2430.0, 37.0, 0.38, 0.066)
	# Mechanical Foley
	sounds["pump_rack"] = _synth_mechanical_double(0.32, 690.0, 1240.0)
	sounds["reload_out"] = _synth_chirp(0.09, 580.0, 290.0, 0.28, 0.18)
	sounds["reload_in"] = _synth_chirp(0.10, 320.0, 760.0, 0.34, 0.22)
	sounds["reload_bolt"] = _synth_mechanical_double(0.16, 1180.0, 1650.0)
	sounds["weapon_swap"] = _synth_whoosh(0.11, 0.38, 0.12, 0.28)
	sounds["dry_fire"] = _synth_chirp(0.035, 1900.0, 900.0, 0.25, 0.15)

	# Material Bullet Impacts
	sounds["impact_concrete"] = _synth_impact(0.14, 470.0, 82.0, 0.66)
	sounds["impact_metal"] = _resonance(1070.0, 30.0, 0.86)
	sounds["hitmarker"] = _resonance(1450.0, 78.0, 0.55)
	sounds["cancel_click"] = _synth_chirp(0.042, 980.0, 1520.0, 0.20, 0.0)
	sounds["headshot_dink"] = _resonance(1980.0, 26.0, 0.69)
	sounds["kill_hitmarker"] = _resonance(770.0, 24.0, 0.48, 0.057)

	# Continuous loops
	var sl := PackedFloat32Array(); sl.resize(SAMPLE_RATE)
	var f1 := 0.0; var f2 := 0.0
	for i in SAMPLE_RATE:
		var r := _rng.randf_range(-1.0, 1.0)
		f1 += 0.24 * (r - f1); f2 += 0.06 * (f1 - f2)
		sl[i] = (f1 - f2) * 0.75
	sounds["slide_loop"] = make_wav(sl, true)

	var gl := PackedFloat32Array(); var gl_n := int(SAMPLE_RATE * 0.5); gl.resize(gl_n)
	for i in gl_n:
		var t := float(i) / SAMPLE_RATE
		gl[i] = sin(TAU * 144.0 * t) * 0.35 + sin(TAU * 288.0 * t) * 0.14
	sounds["glide_loop"] = make_wav(gl, true)

	# Bow draw tension, bowstring twang release & Smart Pistol lock-on chime (appended last for seed stability)
	sounds["bow_draw"] = _synth_chirp(0.11, 220.0, 390.0, 0.24, 0.14)
	var br := PackedFloat32Array(); var br_n := int(SAMPLE_RATE * 0.24); br.resize(br_n)
	var bp := 0.0; var blp := 0.0
	for i in br_n:
		var t := float(i) / SAMPLE_RATE
		var prog := t / 0.24
		bp += TAU * lerpf(310.0, 145.0, minf(1.0, t * 8.0)) / SAMPLE_RATE
		var nz := _rng.randf_range(-1.0, 1.0)
		blp += 0.22 * (nz - blp)
		var twang := (sin(bp) * 0.52 + sin(bp * 2.02) * 0.22) * exp(-t * 16.0)
		var snap := (nz - blp) * 0.65 * exp(-t * 28.0)
		br[i] = (twang + snap) * (1.0 - prog * 0.25)
	sounds["bow_release"] = make_wav(br)
	sounds["smart_lock"] = _synth_chirp(0.055, 1320.0, 1860.0, 0.26, 0.0)

	# Append new reports here to preserve the seed sequence for existing effects.
	sounds["pistol_shot"] = _report(100.0, 185.0, 38.0, 0.79, 0.015, 0.12)
	sounds["heavy_pistol_shot"] = _report(61.0, 152.0, 22.0, 1.02, 0.028, 0.22)
	# A short, filtered sole scrape follows the heel. Keep the rest of the bank deterministic.
	var sole := _synth_impact_raw(0.075, 175.0, 80.0, 0.14)
	var offset := int(0.028 * SAMPLE_RATE)
	heel.resize(offset + sole.size())
	for i in sole.size():
		heel[offset + i] += sole[i] * smoothstep(0.0, 0.004, float(i) / SAMPLE_RATE)
	sounds["footstep"] = make_wav(heel)
	sounds["double_shot"] = _report(48.0, 162.0, 16.0, 1.14, 0.045, 0.29)
	sounds["auto_shot"] = _report(60.0, 188.0, 25.0, 1.01, 0.031, 0.21)
	sounds["beam_rise"] = _charge_rise()
	sounds["flux_pulse"] = _report(54.0, 490.0, 18.0, 0.66, 0.026, 0.28)
	sounds["lever_shot"] = _lever_mix(sounds.rifle_shot, sounds.shotgun_shot, sounds.brass)
	return sounds

# Mix existing bank recordings once. Each discharge plays only its own report,
# so cancelling a pair also cancels the second sound.
func _lever_mix(rifle: AudioStreamWAV, heavy: AudioStreamWAV, brass: AudioStreamWAV) -> AudioStreamWAV:
	var body := heavy.data
	var attack := rifle.data
	var ring := brass.data
	var frames := PackedFloat32Array()
	frames.resize(body.size() / 2)
	var delay := int(0.018 * SAMPLE_RATE)
	for i in frames.size():
		var sample := 0.64 * body.decode_s16(i * 2)
		var snap := int(i * 1.25) * 2
		if snap < attack.size():
			sample += 0.56 * attack.decode_s16(snap)
		var tail := int((i - delay) * 0.65) * 2
		if tail >= 0 and tail < ring.size():
			sample += 0.28 * ring.decode_s16(tail)
		frames[i] = sample / 32768.0
	return make_wav(frames)

func _charge_rise() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(SAMPLE_RATE * 0.5))
	var phase := 0.0
	var hum := 0.0
	for i in samples.size():
		var u := float(i) / samples.size()
		phase += TAU * (140.0 + 680.0 * u * u) / SAMPLE_RATE
		hum += 0.15 * (_rng.randf_range(-1.0, 1.0) - hum)
		var lift := smoothstep(0.0, 0.07, u) * (0.14 + 0.24 * u)
		samples[i] = (sin(phase) + sin(phase * 1.97) * 0.27 + hum * 0.55) * lift
	return make_wav(samples)
