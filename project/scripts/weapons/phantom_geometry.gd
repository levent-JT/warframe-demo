extends "res://scripts/weapons/weapon_mesh_builder.gd"

# CF M200-Phantom (幻影 / 幻神) dedicated PBR vertex-color channel palette
const PHANTOM_CORE := Color(0.14, 0.88, 1.00, 0.04)
const PHANTOM_CREST := Color(0.95, 0.28, 0.44, 0.08)
const PHANTOM_OBSIDIAN := Color(0.055, 0.068, 0.090, 0.18)
const PHANTOM_TITANIUM := Color(0.62, 0.67, 0.75, 0.26)
const PHANTOM_CARBON := Color(0.026, 0.034, 0.046, 0.40)
const PHANTOM_GUNMETAL := Color(0.085, 0.100, 0.122, 0.80)
const PHANTOM_METAL := Color(0.32, 0.36, 0.42, 0.82)
const PHANTOM_GOLD := Color(0.84, 0.62, 0.22, 0.85)
const PHANTOM_CHROME := Color(0.68, 0.74, 0.82, 0.88)
const PHANTOM_SAPPHIRE := Color(0.06, 0.26, 0.48, 0.96)

# 3B. CF M200-PHANTOM (CF M200-幻影 / 幻神 — CheyTac M200 Intervention Heroic Sniper, length 0.79)
func generate() -> void:
	var tip := 0.79
	var shroud := 0.44

	# 1. Angular stealth-faceted CheyTac M200 Intervention receiver (silver-titanium + obsidian-carbon)
	_prism(Vector3(0, 0.090, 0.040), Vector3(0.044, 0.046, 0.288), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.20)
	_prism(Vector3(0, 0.053, 0.054), Vector3(0.040, 0.036, 0.252), PHANTOM_GUNMETAL, Vector3.ZERO, 0.18)
	# Flared beveled stealth magwell collar
	_prism(Vector3(0, 0.036, -0.010), Vector3(0.044, 0.026, 0.088), PHANTOM_OBSIDIAN, Vector3(0.04, 0, 0), 0.22)
	_prism(Vector3(0, 0.026, -0.010), Vector3(0.047, 0.008, 0.092), PHANTOM_TITANIUM, Vector3(0.04, 0, 0), 0.24)
	# Sculpted swept silver-titanium stealth armor cowls + dynamic breathing energy-core chamber slots
	for s: float in [-1.0, 1.0]:
		# Upper faceted titanium armor wing
		_prism(Vector3(0.0235 * s, 0.102, 0.034), Vector3(0.008, 0.022, 0.258), PHANTOM_TITANIUM, Vector3(-0.02, 0, 0.10 * s), 0.26)
		# Lower angled titanium flank skirt
		_prism(Vector3(0.0225 * s, 0.062, 0.054), Vector3(0.007, 0.017, 0.215), PHANTOM_TITANIUM, Vector3(0.02, 0, -0.08 * s), 0.24)
		# Forward swept stealth receiver cheek flare bridging into tubular shroud
		_prism(Vector3(0.0245 * s, 0.086, -0.082), Vector3(0.009, 0.038, 0.072), PHANTOM_TITANIUM, Vector3(-0.18, 0.06 * s, 0), 0.24)
		# Recessed energy-core chamber slot + sapphire crystal backing + glowing plasma bar (COLOR.a < 0.12)
		_prism(Vector3(0.0214 * s, 0.082, 0.026), Vector3(0.0024, 0.017, 0.184), SEAL, Vector3.ZERO, 0.16)
		if not low:
			# Sapphire crystal containment backdrop framing top & bottom of the glowing energy core
			_prism(Vector3(0.0224 * s, 0.082, 0.024), Vector3(0.0020, 0.0145, 0.176), PHANTOM_SAPPHIRE, Vector3.ZERO, 0.22)
		_prism(Vector3(0.0234 * s, 0.082, 0.024), Vector3(0.0026, 0.0082, 0.170), PHANTOM_CORE, Vector3.ZERO, 0.20)
		if not low:
			for k in 4:
				var rz := -0.034 + float(k) * 0.042
				_prism(Vector3(0.0246 * s, 0.082, rz), Vector3(0.0038, 0.019, 0.011), PHANTOM_TITANIUM, Vector3(0.42, 0, 0), 0.22)
			# Hairline gold precision trim & heroic crimson crest capacitor node at rear breach
			_prism(Vector3(0.0250 * s, 0.092, 0.026), Vector3(0.0022, 0.0028, 0.176), PHANTOM_GOLD, Vector3.ZERO, 0.22)
			_prism(Vector3(0.0245 * s, 0.104, 0.146), Vector3(0.0035, 0.006, 0.028), PHANTOM_CREST, Vector3.ZERO, 0.24)
			# Ambidextrous selector switch
			_prism(Vector3(0.024 * s, 0.058, 0.120), Vector3(0.004, 0.006, 0.020), PHANTOM_GOLD, Vector3(0.30, 0, 0), 0.20)

	# Right-flank machined ejection port, fluted chrome bolt & oversized CheyTac M200 tactical bolt handle
	if not low:
		_prism(Vector3(0.0255, 0.095, 0.016), Vector3(0.005, 0.019, 0.068), SEAL, Vector3.ZERO, 0.16)
		_cyl(Vector3(0.024, 0.095, 0.052), Vector3(0.024, 0.095, -0.014), 0.0085, 0.0085, PHANTOM_CHROME, 10)
		_prism(Vector3(0.027, 0.095, 0.018), Vector3(0.0022, 0.0032, 0.054), PHANTOM_CORE, Vector3.ZERO, 0.20)
		# Oversized swept M200 bolt stalk + chunky knurled tactical teardrop knob + gold collar
		_cyl(Vector3(0.022, 0.096, 0.106), Vector3(0.048, 0.083, 0.116), 0.0048, 0.0044, PHANTOM_CHROME, 8)
		_cyl(Vector3(0.045, 0.084, 0.115), Vector3(0.051, 0.080, 0.118), 0.0068, 0.0074, PHANTOM_GOLD, 10)
		_cyl(Vector3(0.050, 0.081, 0.117), Vector3(0.064, 0.072, 0.123), 0.0098, 0.0076, PHANTOM_OBSIDIAN, 10)
		_cyl(Vector3(0.062, 0.073, 0.122), Vector3(0.066, 0.070, 0.124), 0.0068, 0.0038, PHANTOM_CHROME, 8)
		for pz: float in [0.115, -0.042]:
			_cyl(Vector3(-0.025, 0.060, pz), Vector3(0.025, 0.060, pz), 0.0038, 0.0038, PHANTOM_CHROME, 8)

	# 2. Iconic CheyTac M200 tubular vented barrel shroud + top carry handle / bridge rail
	_cyl(Vector3(0, 0.086, -0.095), Vector3(0, 0.086, -shroud), 0.0225, 0.0212, PHANTOM_GUNMETAL, 14)
	_cyl(Vector3(0, 0.086, -shroud + 0.018), Vector3(0, 0.086, -shroud - 0.006), 0.0242, 0.0228, PHANTOM_METAL, 14)
	_cyl(Vector3(0, 0.086, -shroud + 0.004), Vector3(0, 0.086, -shroud - 0.002), 0.0248, 0.0248, PHANTOM_GOLD, 14)
	# Faceted silver-titanium stealth shroud armor panels & ergonomic lower carbon support grip
	for s: float in [-1.0, 1.0]:
		_prism(Vector3(0.0195 * s, 0.098, -0.268), Vector3(0.0085, 0.019, 0.326), PHANTOM_TITANIUM, Vector3(0, 0, 0.24 * s), 0.26)
		_prism(Vector3(0.0195 * s, 0.072, -0.268), Vector3(0.0075, 0.016, 0.320), PHANTOM_OBSIDIAN, Vector3(0, 0, -0.24 * s), 0.26)
		# Recessed dark vent channel + glowing plasma conduit segmented by 7 angled titanium heat-port ribs
		_prism(Vector3(0.0212 * s, 0.086, -0.270), Vector3(0.0034, 0.0145, 0.312), SEAL, Vector3.ZERO, 0.20)
		_prism(Vector3(0.0226 * s, 0.086, -0.270), Vector3(0.0024, 0.0072, 0.306), PHANTOM_CORE, Vector3.ZERO, 0.20)
		if not low:
			for k in 7:
				var vz := -0.132 - float(k) * 0.044
				_prism(Vector3(0.0236 * s, 0.086, vz), Vector3(0.0036, 0.017, 0.015), PHANTOM_TITANIUM, Vector3(0.36, 0, 0), 0.22)
				_prism(Vector3(0.0242 * s, 0.086, vz), Vector3(0.0022, 0.014, 0.0045), PHANTOM_CHROME, Vector3(0.36, 0, 0), 0.20)
	# Contoured ballistic carbon-Kevlar lower forend grip pad cradling support hand at z = -0.18
	_prism(Vector3(0, 0.057, -0.224), Vector3(0.032, 0.014, 0.218), PHANTOM_CARBON, Vector3.ZERO, 0.28)
	if not low:
		for k in 5:
			var gz := -0.140 - float(k) * 0.040
			_prism(Vector3(0, 0.050, gz), Vector3(0.028, 0.004, 0.012), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.24)

	# Signature CheyTac M200 elevated top carry handle / bridge rail (open clearance under bridge)
	_prism(Vector3(0, 0.111, -0.128), Vector3(0.022, 0.019, 0.030), PHANTOM_METAL, Vector3(0.32, 0, 0), 0.20)
	_prism(Vector3(0, 0.111, -0.348), Vector3(0.022, 0.019, 0.030), PHANTOM_METAL, Vector3(-0.32, 0, 0), 0.20)
	_prism(Vector3(0, 0.117, -0.245), Vector3(0.025, 0.007, 0.275), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.22)
	if not low:
		for s: float in [-1.0, 1.0]:
			_prism(Vector3(0.0135 * s, 0.117, -0.245), Vector3(0.0032, 0.0055, 0.255), PHANTOM_TITANIUM, Vector3.ZERO, 0.24)
			_prism(Vector3(0.0148 * s, 0.117, -0.245), Vector3(0.0018, 0.0024, 0.220), PHANTOM_CORE, Vector3.ZERO, 0.22)
	_rail(0.120, -shroud + 0.012, 0.172, 0.022, PHANTOM_GUNMETAL)

	# 3. Integrated foldable M200 twin-leg forward bipod with quick-release foot pads
	_prism(Vector3(0, 0.055, -0.432), Vector3(0.034, 0.016, 0.028), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.20)
	_cyl(Vector3(-0.024, 0.053, -0.432), Vector3(0.024, 0.053, -0.432), 0.0055, 0.0055, PHANTOM_METAL, 8)
	for s: float in [-1.0, 1.0]:
		var leg_a := Vector3(0.023 * s, 0.053, -0.434)
		var leg_mid := Vector3(0.029 * s, 0.051, -0.530)
		var leg_b := Vector3(0.032 * s, 0.050, -0.594)
		_cyl(leg_a, leg_mid, 0.0072, 0.0066, PHANTOM_OBSIDIAN, 8)
		_cyl(leg_mid, leg_b, 0.0050, 0.0046, PHANTOM_CHROME, 8)
		if not low:
			_cyl(leg_mid + Vector3(0, 0, 0.008), leg_mid - Vector3(0, 0, 0.008), 0.0078, 0.0078, PHANTOM_GOLD, 8)
		# Quick-release tactical bipod foot pad
		_prism(Vector3(0.033 * s, 0.049, -0.602), Vector3(0.015, 0.017, 0.018), PHANTOM_CARBON, Vector3(0.18, 0, 0.10 * s), 0.22)
		if not low:
			_prism(Vector3(0.033 * s, 0.049, -0.610), Vector3(0.017, 0.014, 0.005), PHANTOM_METAL, Vector3(0.18, 0, 0.10 * s), 0.20)

	# 4. Heavy free-floating fluted barrel + massive iconic M200 flat twin-chamber rectangular muzzle brake
	_cyl(Vector3(0, 0.086, -shroud + 0.01), Vector3(0, 0.086, -tip + 0.080), 0.0155, 0.0138, PHANTOM_GUNMETAL, 14)
	if not low:
		for k in 6:
			var ang := float(k) * TAU / 6.0
			var off := Vector3(cos(ang) * 0.0142, sin(ang) * 0.0142, 0.0)
			_cyl(Vector3(0, 0.086, -shroud - 0.012) + off, Vector3(0, 0.086, -tip + 0.098) + off, 0.0020, 0.0018, PHANTOM_CHROME, 6)
		# Sleek forward harmonic plasma cooling fins on barrel root
		for s: float in [-1.0, 1.0]:
			_prism(Vector3(0.0165 * s, 0.086, -0.495), Vector3(0.0045, 0.009, 0.095), PHANTOM_TITANIUM, Vector3.ZERO, 0.24)
			_prism(Vector3(0.0182 * s, 0.086, -0.495), Vector3(0.0020, 0.0032, 0.082), PHANTOM_CORE, Vector3.ZERO, 0.22)
	# Massive iconic M200 flat twin-chamber rectangular muzzle brake pinned to exact z = -0.790
	_cyl(Vector3(0, 0.086, -tip + 0.094), Vector3(0, 0.086, -tip + 0.074), 0.0175, 0.0185, PHANTOM_METAL, 12)
	_cyl(Vector3(0, 0.086, -tip + 0.082), Vector3(0, 0.086, -tip + 0.076), 0.0195, 0.0195, PHANTOM_GOLD, 12)
	_prism(Vector3(0, 0.086, -tip + 0.039), Vector3(0.056, 0.028, 0.076), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.16)
	_prism(Vector3(0, 0.099, -tip + 0.041), Vector3(0.048, 0.0055, 0.070), PHANTOM_TITANIUM, Vector3.ZERO, 0.22)
	_prism(Vector3(0, 0.073, -tip + 0.041), Vector3(0.048, 0.0055, 0.070), PHANTOM_TITANIUM, Vector3.ZERO, 0.22)
	if not low:
		for k in 2:
			var bz := -tip + 0.022 + float(k) * 0.032
			_prism(Vector3(0, 0.086, bz), Vector3(0.060, 0.0155, 0.014), SEAL, Vector3.ZERO, 0.14)
			_prism(Vector3(0, 0.086, bz + 0.011), Vector3(0.058, 0.022, 0.0055), PHANTOM_CHROME, Vector3.ZERO, 0.18)
			_prism(Vector3(0, 0.086, bz - 0.004), Vector3(0.0615, 0.0042, 0.0030), PHANTOM_CORE, Vector3.ZERO, 0.20)
		_prism(Vector3(0, 0.086, -tip + 0.004), Vector3(0.058, 0.029, 0.0075), PHANTOM_METAL, Vector3.ZERO, 0.18)
	_cyl(Vector3(0, 0.086, -tip + 0.008), Vector3(0, 0.086, -tip - 0.001), 0.0092, 0.0092, SEAL, 10)

	# 5. M200 collapsible twin-rod sniper buttstock with angled monopod, raised cheek rest & glowing inlays (z = 0.168..0.355)
	_prism(Vector3(0, 0.074, 0.178), Vector3(0.042, 0.054, 0.028), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.20)
	_prism(Vector3(0, 0.074, 0.182), Vector3(0.045, 0.024, 0.016), PHANTOM_TITANIUM, Vector3.ZERO, 0.22)
	# Twin parallel polished chrome collapsible M200 stock guide rods
	for s: float in [-1.0, 1.0]:
		_cyl(Vector3(0.019 * s, 0.082, 0.168), Vector3(0.019 * s, 0.082, 0.344), 0.0052, 0.0052, PHANTOM_CHROME, 10)
		_cyl(Vector3(0.019 * s, 0.082, 0.184), Vector3(0.019 * s, 0.082, 0.206), 0.0072, 0.0072, PHANTOM_OBSIDIAN, 10)
	# Central structural spine & raised sculpted stealth cheek rest
	_prism(Vector3(0, 0.048, 0.264), Vector3(0.022, 0.016, 0.162), PHANTOM_METAL, Vector3(-0.10, 0, 0), 0.20)
	_prism(Vector3(0, 0.108, 0.266), Vector3(0.038, 0.018, 0.104), PHANTOM_CARBON, Vector3.ZERO, 0.26)
	for s: float in [-1.0, 1.0]:
		_prism(Vector3(0.0205 * s, 0.098, 0.266), Vector3(0.0055, 0.022, 0.112), PHANTOM_TITANIUM, Vector3(0, 0, 0.12 * s), 0.24)
		if not low:
			_prism(Vector3(0.0235 * s, 0.096, 0.266), Vector3(0.0020, 0.0038, 0.092), PHANTOM_CORE, Vector3.ZERO, 0.22)
	for rz: float in [0.234, 0.296]:
		_cyl(Vector3(0, 0.082, rz), Vector3(0, 0.104, rz), 0.0042, 0.0042, PHANTOM_CHROME, 8)
	# Angled tactical rear monopod tucked cleanly beneath stock
	_cyl(Vector3(0, 0.044, 0.318), Vector3(0, 0.002, 0.296), 0.0072, 0.0064, PHANTOM_METAL, 8)
	_cyl(Vector3(0, 0.022, 0.307), Vector3(0, 0.012, 0.302), 0.0092, 0.0092, PHANTOM_GOLD, 8)
	_prism(Vector3(0, -0.002, 0.294), Vector3(0.016, 0.010, 0.022), PHANTOM_CARBON, Vector3.ZERO, 0.22)
	# Contoured tactical shoulder recoil buttpad ending cleanly at z = 0.355
	_prism(Vector3(0, 0.052, 0.336), Vector3(0.042, 0.108, 0.016), PHANTOM_TITANIUM, Vector3.ZERO, 0.20)
	_prism(Vector3(0, 0.052, 0.347), Vector3(0.040, 0.118, 0.016), PHANTOM_CARBON, Vector3.ZERO, 0.24)
	if not low:
		_prism(Vector3(0, 0.094, 0.344), Vector3(0.022, 0.0045, 0.008), PHANTOM_CREST, Vector3.ZERO, 0.22)

	# 6. Sleek wide-aperture CF 幻神 high-tech sniper scope
	_sniper_scope_phantom(0.123)

	# 7. Angled translucent-window box magazine revealing stacked glowing cyan/gold precision rounds
	var mag_rake := 0.04
	var mag_dir := Vector3(0, -cos(mag_rake), sin(mag_rake))
	var mag_top := Vector3(0, 0.028, -0.010)
	var mag_len := 0.098
	var mag_mid := mag_top + mag_dir * (mag_len * 0.52)
	var mag_foot := mag_top + mag_dir * (mag_len + 0.006)
	_prism(mag_mid, Vector3(0.032, mag_len, 0.072), PHANTOM_OBSIDIAN, Vector3(mag_rake, 0, 0), 0.18)
	_prism(mag_foot, Vector3(0.036, 0.016, 0.078), PHANTOM_TITANIUM, Vector3(mag_rake, 0, 0), 0.20)
	_prism(mag_foot + mag_dir * 0.008, Vector3(0.038, 0.0045, 0.080), PHANTOM_GOLD, Vector3(mag_rake, 0, 0), 0.22)
	if not low:
		# Translucent sapphire side windows + 4 stacked .408 precision brass/cyan rounds visible inside
		for s: float in [-1.0, 1.0]:
			_prism(mag_mid + Vector3(0.0156 * s, 0.0, 0.0), Vector3(0.0032, 0.068, 0.054), PHANTOM_SAPPHIRE, Vector3(mag_rake, 0, 0), 0.20)
			for k in 4:
				var rf := 0.22 + float(k) * 0.19
				var rp := mag_top + mag_dir * (mag_len * rf)
				# Gold precision cartridge casing (rear half) + energized cyan ballistic projectile tip (front half)
				_cyl(Vector3(0.0168 * s, rp.y, rp.z + 0.022), Vector3(0.0168 * s, rp.y, rp.z - 0.006), 0.0036, 0.0034, PHANTOM_GOLD, 6)
				_cyl(Vector3(0.0168 * s, rp.y, rp.z - 0.006), Vector3(0.0168 * s, rp.y, rp.z - 0.024), 0.0032, 0.0012, PHANTOM_CORE, 6)

	# 8. Ergonomic pistol grip & trigger guard (100% compatible with hand IK at z = 0.145)
	_ergo_grip_and_trigger()
	if not low:
		for s: float in [-1.0, 1.0]:
			_prism(Vector3(0.0162 * s, -0.012, 0.146), Vector3(0.0032, 0.074, 0.024), PHANTOM_TITANIUM, Vector3(-0.28, 0, 0), 0.26)
			_prism(Vector3(0.0172 * s, -0.012, 0.146), Vector3(0.0016, 0.052, 0.004), PHANTOM_CORE, Vector3(-0.28, 0, 0), 0.24)

# Wide-aperture CF 幻神 high-tech sniper scope (angular stealth hood + glowing status strips + sapphire glass + parallax turret)
func _sniper_scope_phantom(y_base: float) -> void:
	var y := y_base + 0.048
	# Skeletonized cantilever rail base & twin faceted 34mm titanium scope rings
	_prism(Vector3(0, y_base + 0.009, -0.004), Vector3(0.028, 0.012, 0.192), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.20)
	for rz: float in [0.068, -0.072]:
		_prism(Vector3(0, y_base + 0.026, rz), Vector3(0.024, 0.028, 0.024), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.20)
		_cyl(Vector3(0, y, rz + 0.013), Vector3(0, y, rz - 0.013), 0.0235, 0.0235, PHANTOM_TITANIUM, 14)
		if not low:
			for s: float in [-1.0, 1.0]:
				_prism(Vector3(0.0225 * s, y, rz), Vector3(0.007, 0.011, 0.022), PHANTOM_METAL, Vector3.ZERO, 0.20)
				_cyl(Vector3(0.024 * s, y + 0.006, rz), Vector3(0.027 * s, y + 0.006, rz), 0.0024, 0.0024, PHANTOM_GOLD, 6)
	# Ocular bell, zoom ring & recessed sapphire eyepiece lens
	_cyl(Vector3(0, y, 0.206), Vector3(0, y, 0.156), 0.023, 0.022, PHANTOM_OBSIDIAN, 16)
	_cyl(Vector3(0, y, 0.156), Vector3(0, y, 0.124), 0.022, 0.0175, PHANTOM_GUNMETAL, 16)
	_cyl(Vector3(0, y, 0.148), Vector3(0, y, 0.134), 0.0248, 0.0248, PHANTOM_TITANIUM, 14)
	_cyl(Vector3(0, y, 0.143), Vector3(0, y, 0.139), 0.0254, 0.0254, PHANTOM_GOLD, 14)
	_cyl(Vector3(0, y, 0.204), Vector3(0, y, 0.208), 0.0185, 0.0185, PHANTOM_SAPPHIRE, 14)
	# Main 34mm tube & flared wide-aperture objective bell
	_cyl(Vector3(0, y, 0.124), Vector3(0, y, -0.104), 0.0172, 0.0172, PHANTOM_GUNMETAL, 16)
	_cyl(Vector3(0, y, -0.104), Vector3(0, y, -0.184), 0.0172, 0.0285, PHANTOM_OBSIDIAN, 16)
	_cyl(Vector3(0, y, -0.184), Vector3(0, y, -0.276), 0.0285, 0.0285, PHANTOM_OBSIDIAN, 16)
	# Signature angular futuristic CF 幻神 outer stealth armor hood wrapping the wide objective bell
	_prism(Vector3(0, y + 0.024, -0.222), Vector3(0.050, 0.011, 0.124), PHANTOM_TITANIUM, Vector3(-0.04, 0, 0), 0.28)
	_prism(Vector3(0, y - 0.024, -0.214), Vector3(0.044, 0.010, 0.104), PHANTOM_OBSIDIAN, Vector3(0.04, 0, 0), 0.26)
	for s: float in [-1.0, 1.0]:
		_prism(Vector3(0.029 * s, y + 0.002, -0.218), Vector3(0.009, 0.042, 0.118), PHANTOM_TITANIUM, Vector3(0, 0, 0.14 * s), 0.28)
		if not low:
			# Glowing micro holographic status strips framing the futuristic scope hood
			_prism(Vector3(0.0335 * s, y + 0.006, -0.214), Vector3(0.0026, 0.0042, 0.096), PHANTOM_CORE, Vector3.ZERO, 0.22)
			_prism(Vector3(0.0325 * s, y - 0.008, -0.198), Vector3(0.0024, 0.0030, 0.056), PHANTOM_GOLD, Vector3.ZERO, 0.22)
	# Wide sapphire anti-reflective objective lens recessed cleanly inside futuristic hood
	_cyl(Vector3(0, y, -0.244), Vector3(0, y, -0.248), 0.0245, 0.0245, PHANTOM_SAPPHIRE, 16)
	_cyl(Vector3(0, y, -0.270), Vector3(0, y, -0.278), 0.0298, 0.0298, PHANTOM_CHROME, 16)
	# Precision elevation, windage & oversized left-side parallax turret wheel
	_prism(Vector3(0, y, -0.004), Vector3(0.038, 0.038, 0.036), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.20)
	_cyl(Vector3(0, y + 0.018, -0.004), Vector3(0, y + 0.042, -0.004), 0.0135, 0.0128, PHANTOM_METAL, 12)
	_cyl(Vector3(0, y + 0.035, -0.004), Vector3(0, y + 0.040, -0.004), 0.0144, 0.0144, PHANTOM_GOLD, 12)
	_cyl(Vector3(0.018, y, -0.004), Vector3(0.038, y, -0.004), 0.0115, 0.0110, PHANTOM_METAL, 10)
	# Prominent left-side parallax adjustment turret with chrome knurl & glowing cyan index ring
	_cyl(Vector3(-0.018, y, -0.004), Vector3(-0.038, y, -0.004), 0.0145, 0.0140, PHANTOM_OBSIDIAN, 14)
	_cyl(Vector3(-0.035, y, -0.004), Vector3(-0.040, y, -0.004), 0.0156, 0.0152, PHANTOM_CHROME, 14)
	if not low:
		_cyl(Vector3(-0.028, y, -0.004), Vector3(-0.032, y, -0.004), 0.0154, 0.0154, PHANTOM_CORE, 14)
		# Shooter-facing digital status micro-bar & top rangefinder micro-diode
		_prism(Vector3(0, y + 0.025, 0.122), Vector3(0.018, 0.0045, 0.008), PHANTOM_CORE, Vector3.ZERO, 0.24)
		_prism(Vector3(0, y + 0.031, -0.175), Vector3(0.010, 0.006, 0.016), PHANTOM_OBSIDIAN, Vector3.ZERO, 0.22)
		_cyl(Vector3(0, y + 0.031, -0.184), Vector3(0, y + 0.031, -0.186), 0.0022, 0.0022, PHANTOM_CREST, 6)
		_cyl(Vector3(0, y + 0.022, 0.141), Vector3(0.012, y + 0.032, 0.141), 0.0032, 0.0024, PHANTOM_CHROME, 6)
