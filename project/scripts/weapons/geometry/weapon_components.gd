extends "res://scripts/weapons/weapon_mesh_builder.gd"

var separate_optic := false

# Sleek tactical hooded reflex optic (coated lens + tiny internal tritium dot, no glowing hood).
func _reflex_optic(z: float, y_base: float, accent: Color, winged := false) -> void:
	if separate_optic:
		return
	_prism(Vector3(0,y_base+0.008,z),Vector3(0.028,0.014,0.068),ANODIZED,Vector3.ZERO,0.18)
	_prism(Vector3(0,y_base+0.019,z-0.002),Vector3(0.032,0.010,0.062),BLACK,Vector3.ZERO,0.16)
	# Armored open hood framing the coated glass window.
	for s: float in [-1.0,1.0]:
		_prism(Vector3(0.0165*s,y_base+0.037,z-0.004),Vector3(0.0055,0.030,0.052),ANODIZED,Vector3(0,0,0.08*s),0.22)
		if not low:
			_prism(Vector3(0.0195*s,y_base+0.035,z-0.004),Vector3(0.0022,0.005,0.034),accent,Vector3.ZERO,0.25)
			if winged:
				_prism(Vector3(0.021*s,y_base+0.033,z-0.010),Vector3(0.004,0.024,0.024),IRON,Vector3(-0.22,0,0.12*s),0.22)
	_prism(Vector3(0,y_base+0.052,z-0.004),Vector3(0.036,0.0055,0.048),ANODIZED,Vector3.ZERO,0.22)
	# Recessed dark anti-reflective lens + pin-point reticle dot.
	_prism(Vector3(0,y_base+0.036,z-0.018),Vector3(0.024,0.021,0.003),LENS,Vector3(0.08,0,0),0.25)
	if not low:
		_cyl(Vector3(0,y_base+0.036,z-0.015),Vector3(0,y_base+0.036,z-0.013),0.0018,0.0018,GLOW,6)
		_cyl(Vector3(0.017,y_base+0.011,z+0.014),Vector3(0.022,y_base+0.011,z+0.014),0.0045,0.0045,EDGE,8)
		_cyl(Vector3(0.018,y_base+0.024,z+0.012),Vector3(0.022,y_base+0.024,z+0.012),0.0035,0.0035,IRON,8)

# Full long-range precision sniper scope with twin rings, 3 turrets, objective bell & sunshade.
func _sniper_scope(y_base: float, accent: Color) -> void:
	var y := y_base+0.048
	# Cantilever rail base and twin machined 34mm scope rings.
	_prism(Vector3(0,y_base+0.009,0.0),Vector3(0.026,0.012,0.185),ANODIZED,Vector3.ZERO,0.18)
	for rz: float in [0.068,-0.072]:
		_prism(Vector3(0,y_base+0.026,rz),Vector3(0.022,0.028,0.022),BLACK,Vector3.ZERO,0.18)
		_cyl(Vector3(0,y,rz+0.012),Vector3(0,y,rz-0.012),0.0225,0.0225,ANODIZED,14)
		if not low:
			for s: float in [-1.0,1.0]:
				_prism(Vector3(0.021*s,y,rz),Vector3(0.007,0.010,0.020),IRON,Vector3.ZERO,0.20)
	# Ocular eyepiece bell, throw ring, main tube, flared objective bell & sunshade.
	_cyl(Vector3(0,y,0.205),Vector3(0,y,0.155),0.022,0.0215,ANODIZED,16)
	_cyl(Vector3(0,y,0.155),Vector3(0,y,0.125),0.021,0.017,BLACK,16)
	_cyl(Vector3(0,y,0.145),Vector3(0,y,0.132),0.0235,0.0235,accent,14)
	_cyl(Vector3(0,y,0.125),Vector3(0,y,-0.105),0.0165,0.0165,BLACK,16)
	_cyl(Vector3(0,y,-0.105),Vector3(0,y,-0.185),0.0165,0.0275,ANODIZED,16)
	_cyl(Vector3(0,y,-0.185),Vector3(0,y,-0.275),0.0275,0.0275,BLACK,16)
	_cyl(Vector3(0,y,-0.268),Vector3(0,y,-0.276),0.0285,0.0285,IRON,16)
	# Coated dark glass lenses at eyepiece and recessed inside sunshade.
	_cyl(Vector3(0,y,0.204),Vector3(0,y,0.208),0.017,0.017,LENS,12)
	_cyl(Vector3(0,y,-0.240),Vector3(0,y,-0.244),0.023,0.023,LENS,12)
	# Elevation, windage and parallax turret knobs.
	_prism(Vector3(0,y,-0.004),Vector3(0.036,0.036,0.034),ANODIZED,Vector3.ZERO,0.20)
	_cyl(Vector3(0,y+0.017,-0.004),Vector3(0,y+0.039,-0.004),0.0125,0.012,IRON,12)
	_cyl(Vector3(0,y+0.034,-0.004),Vector3(0,y+0.038,-0.004),0.0132,0.0132,accent,12)
	_cyl(Vector3(0.017,y,-0.004),Vector3(0.036,y,-0.004),0.011,0.0105,IRON,10)
	_cyl(Vector3(-0.017,y,-0.004),Vector3(-0.033,y,-0.004),0.0115,0.011,BLACK,10)
	if not low:
		_cyl(Vector3(0,y+0.021,0.138),Vector3(0.010,y+0.030,0.138),0.003,0.0022,EDGE,6)

# Class-specific machined muzzle brakes / compensators pinned to z_tip.
func _muzzle_brake(z_tip: float, y: float, style_kind: int, accent: Color) -> void:
	match style_kind:
		0:
			# Dual-chamber tactical DMR / burst compensator.
			_cyl(Vector3(0,y,z_tip+0.056),Vector3(0,y,z_tip+0.044),0.014,0.015,IRON,12)
			_prism(Vector3(0,y,z_tip+0.023),Vector3(0.026,0.022,0.044),BLACK,Vector3.ZERO,0.22)
			if not low:
				for k in 2:
					_prism(Vector3(0,y,z_tip+0.014+float(k)*0.018),Vector3(0.028,0.011,0.007),SEAL,Vector3.ZERO,0.18)
				_cyl(Vector3(0,y,z_tip+0.047),Vector3(0,y,z_tip+0.043),0.0158,0.0158,accent,10)
		1:
			# Heavy angled multi-baffle Barrett-style tank muzzle brake.
			_cyl(Vector3(0,y,z_tip+0.078),Vector3(0,y,z_tip+0.064),0.017,0.018,IRON,12)
			_prism(Vector3(0,y,z_tip+0.033),Vector3(0.046,0.027,0.064),BLACK,Vector3.ZERO,0.18)
			if not low:
				for k in 2:
					_prism(Vector3(0,y,z_tip+0.018+float(k)*0.026),Vector3(0.050,0.015,0.011),SEAL,Vector3.ZERO,0.15)
				_prism(Vector3(0,y,z_tip+0.004),Vector3(0.048,0.028,0.008),IRON,Vector3.ZERO,0.20)
		2:
			# Compact PDW fluted flash hider.
			_cyl(Vector3(0,y,z_tip+0.038),Vector3(0,y,z_tip+0.002),0.014,0.0155,IRON,12)
			if not low:
				_cyl(Vector3(0,y,z_tip+0.036),Vector3(0,y,z_tip+0.031),0.0165,0.0165,accent,12)
				for s: float in [-1.0,1.0]:
					_prism(Vector3(0.014*s,y,z_tip+0.014),Vector3(0.004,0.007,0.018),SEAL,Vector3.ZERO,0.20)
		3:
			# Heavy perforated LMG rotary flash suppressor.
			_cyl(Vector3(0,y,z_tip+0.068),Vector3(0,y,z_tip+0.002),0.024,0.022,IRON,14)
			_cyl(Vector3(0,y,z_tip+0.064),Vector3(0,y,z_tip+0.052),0.026,0.026,accent,14)
			_cyl(Vector3(0,y,z_tip+0.010),Vector3(0,y,z_tip+0.002),0.025,0.023,BLACK,14)
	_cyl(Vector3(0,y,z_tip+0.008),Vector3(0,y,z_tip-0.001),0.0085,0.0085,SEAL,10)

# Realistic slim curved / angled tactical magazine with anodized baseplate (never emissive).
func _curved_mag(z_well: float, y_top: float, length: float, depth: float, width: float, rake: float, accent: Color) -> void:
	var dir := Vector3(0,-cos(rake),sin(rake))
	var mid := Vector3(0,y_top,z_well)+dir*(length*0.52)
	var foot := Vector3(0,y_top,z_well)+dir*(length+0.006)
	_prism(mid,Vector3(width,length,depth),SUIT,Vector3(rake,0,0),0.18)
	_prism(foot,Vector3(width+0.004,0.016,depth+0.006),ANODIZED,Vector3(rake,0,0),0.18)
	if not low:
		_prism(foot+dir*0.008,Vector3(width+0.005,0.0045,depth+0.007),accent,Vector3(rake,0,0),0.20)
		for k in 3:
			var f := 0.25+float(k)*0.24
			var rib := Vector3(0,y_top,z_well)+dir*(length*f)
			_prism(rib,Vector3(width+0.0025,0.007,depth*0.86),BLACK,Vector3(rake,0,0),0.20)

# Class-specific skeletonized / precision / PDW / shotgun buttstocks matching z=0.18..0.355.
func _tactical_stock(style_kind: int, accent: Color) -> void:
	match style_kind:
		0:
			# Skeletonized tactical carbine / DMR stock.
			_cyl(Vector3(0,0.088,0.175),Vector3(0,0.084,0.342),0.014,0.013,ANODIZED,10)
			_prism(Vector3(0,0.096,0.268),Vector3(0.032,0.024,0.140),SUIT,Vector3(0.03,0,0),0.24)
			_prism(Vector3(0,0.036,0.262),Vector3(0.020,0.016,0.145),ANODIZED,Vector3(-0.32,0,0),0.22)
			_prism(Vector3(0,0.044,0.346),Vector3(0.034,0.118,0.020),SUIT,Vector3.ZERO,0.20)
			if not low:
				_prism(Vector3(0,0.044,0.334),Vector3(0.026,0.105,0.012),IRON,Vector3.ZERO,0.18)
				_prism(Vector3(0,0.092,0.268),Vector3(0.034,0.0045,0.088),accent,Vector3(0.03,0,0),0.22)
		1:
			# Precision sniper chassis stock with elevated cheek riser and monopod strut.
			_prism(Vector3(0,0.082,0.258),Vector3(0.034,0.030,0.170),PLATE,Vector3.ZERO,0.18)
			_prism(Vector3(0,0.112,0.266),Vector3(0.036,0.018,0.108),SUIT,Vector3.ZERO,0.25)
			for rz: float in [0.232,0.296]:
				_cyl(Vector3(0,0.094,rz),Vector3(0,0.108,rz),0.0045,0.0045,EDGE,8)
			_prism(Vector3(0,0.020,0.265),Vector3(0.022,0.018,0.150),ANODIZED,Vector3(-0.16,0,0),0.20)
			_prism(Vector3(0,0.048,0.348),Vector3(0.038,0.122,0.022),SUIT,Vector3.ZERO,0.20)
			_cyl(Vector3(0,-0.012,0.312),Vector3(0,0.022,0.312),0.007,0.007,IRON,8)
		2:
			# Compact collapsible twin-rod PDW buttstock.
			for s: float in [-1.0,1.0]:
				_cyl(Vector3(0.018*s,0.078,0.160),Vector3(0.018*s,0.072,0.315),0.005,0.005,EDGE,8)
			_prism(Vector3(0,0.052,0.318),Vector3(0.044,0.088,0.018),SUIT,Vector3.ZERO,0.22)
			_prism(Vector3(0,0.052,0.308),Vector3(0.040,0.078,0.010),ANODIZED,Vector3.ZERO,0.20)
		3:
			# Swept break-action shotgun stock.
			_prism(Vector3(0,0.048,0.262),Vector3(0.036,0.068,0.170),WOOD,Vector3(-0.22,0,0),0.26)
			_prism(Vector3(0,0.028,0.348),Vector3(0.038,0.114,0.022),SUIT,Vector3.ZERO,0.22)
		4:
			# Reinforced LMG truss stock with heavy shoulder pad.
			_prism(Vector3(0,0.082,0.260),Vector3(0.038,0.032,0.165),IRON,Vector3.ZERO,0.18)
			_prism(Vector3(0,0.028,0.260),Vector3(0.026,0.020,0.155),ANODIZED,Vector3(-0.24,0,0),0.18)
			_prism(Vector3(0,0.046,0.348),Vector3(0.042,0.126,0.024),SUIT,Vector3.ZERO,0.20)
			if not low:
				_prism(Vector3(0,0.082,0.260),Vector3(0.040,0.006,0.115),accent,Vector3.ZERO,0.20)
		5:
			# Lightweight skeletal crossbow thumbhole stock.
			_prism(Vector3(0,0.086,0.262),Vector3(0.028,0.022,0.162),VIOLET_PLATE,Vector3.ZERO,0.22)
			_prism(Vector3(0,0.034,0.268),Vector3(0.020,0.014,0.140),ANODIZED,Vector3(-0.26,0,0),0.22)
			_prism(Vector3(0,0.050,0.346),Vector3(0.032,0.104,0.018),SUIT,Vector3.ZERO,0.22)

# Detailed receiver furniture: ejection port, bolt carrier, charging handle, brass deflector, selector.
func _receiver_detail(y_upper: float, z_port: float, half_w: float, accent: Color, bolt_action := false) -> void:
	if low: return
	# Ejection port recess + machined chrome bolt carrier on right flank.
	_prism(Vector3(half_w+0.001,y_upper,z_port),Vector3(0.005,0.018,0.064),SEAL,Vector3.ZERO,0.16)
	_prism(Vector3(half_w+0.002,y_upper,z_port+0.002),Vector3(0.004,0.014,0.056),EDGE,Vector3.ZERO,0.18)
	# Brass deflector & forward assist.
	_prism(Vector3(half_w+0.005,y_upper-0.002,z_port+0.042),Vector3(0.008,0.016,0.012),ANODIZED,Vector3(0,0.45,0),0.20)
	if bolt_action:
		_cyl(Vector3(half_w,y_upper+0.002,0.106),Vector3(half_w+0.022,y_upper-0.010,0.114),0.0042,0.0038,EDGE,8)
		_cyl(Vector3(half_w+0.020,y_upper-0.009,0.113),Vector3(half_w+0.031,y_upper-0.016,0.118),0.0085,0.0072,IRON,10)
	else:
		# Ambidextrous rear charging handle wings.
		_prism(Vector3(0,y_upper+0.016,0.168),Vector3(half_w*2.0+0.018,0.008,0.016),IRON,Vector3.ZERO,0.22)
	# Takedown pins & fire selector.
	for pz: float in [0.115,-0.042]:
		_cyl(Vector3(-half_w-0.002,y_upper-0.034,pz),Vector3(half_w+0.002,y_upper-0.034,pz),0.0038,0.0038,EDGE,8)
	for s: float in [-1.0,1.0]:
		_prism(Vector3((half_w+0.002)*s,y_upper-0.036,0.120),Vector3(0.004,0.006,0.018),accent,Vector3(0.32,0,0),0.20)
