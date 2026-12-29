extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	_deck(0,0,36,5,4.2)
	_deck(0,0,5,36,8.4)
	for s: float in BOTH:
		b.add_ramp(Vector3(s*22,0,0),Vector3(8,4.2,5),"-x" if s>0 else "+x")
		_block(s*12,0,3,4,3.6)
		_block(0,s*13,4,3,7.8,"wall_grip")
		for t: float in BOTH:
			_block(s*10,t*11,7,2,1.45)
			_deck(s*6,t*7,5,4,4.5)
			_block(s*17,t*12,3,7,5)
