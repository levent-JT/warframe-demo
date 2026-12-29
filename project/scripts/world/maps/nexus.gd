extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	for s: float in BOTH:
		_block(s*8,0,3.2,10,8.0,"dark_steel")
		_deck(s*8,0,6,15,8.6)
		_block(0,s*9,7,2,3)
		b.add_ramp(Vector3(0,0,s*15),Vector3(7,3,10),"-z" if s>0 else "+z")
		for t: float in BOTH:
			_block(s*14,t*13,4,4,3)
			_deck(s*10,t*11,6,5,5.7)
			_block(s*19,t*4,2,9,2.1)
		_deck(0,s*4,13,3,6.4)
	_deck(0,0,9,9,3.0)
	_ring(Vector3(0,9,0),5,true,0.22)
