extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	for s: float in BOTH:
		for t: float in BOTH:
			_block(s*6,t*11,1.5,14,6,"wall_grip")
			_block(s*16,t*9,2,10,3)
			_deck(s*11,t*11,11,12,6.62)
			p.add_slide_arch(s*11,t*5)
		_block(s*3,s*8,3,2,1.4)
		p.add_sky_truss_arch(0,s*12,12,6.7)
		_deck(0,s*18,14,3,6.62)
	_block(0,0,4,4,1.8,"steel")
