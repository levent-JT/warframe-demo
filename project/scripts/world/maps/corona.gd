extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	_ring(Vector3(0,10,0),7.1,true,0.34)
	_ring(Vector3(0,10,0),6.52,true,0.10)
	_ring(Vector3(0,0.02,0),10.8,false,0.055)
	_deck(0,0,12,7,3)
	for s: float in BOTH:
		_block(s*7,0,2.2,5,11,"wall_grip")
		b.add_ramp(Vector3(0,0,s*7.5),Vector3(5,3,8),"-z" if s>0 else "+z")
		_block(s*17,0,5,15,4)
		for t: float in BOTH:
			_block(s*11,t*14,6,2,2.2)
			_block(s*17,t*10,5,4,1.8,"steel")
			_deck(s*11,t*4,4,4,6.2)
