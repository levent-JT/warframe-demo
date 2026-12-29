extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	for s: float in BOTH:
		for t: float in BOTH:
			_block(s*12,t*6,9,2,4)
			_block(s*16,t*11,1.8,8,4)
			_block(s*5,t*14,2,6,2)
			_deck(s*8,t*10,6,6,5.6)
		_block(s*4,0,2,6,6.8,"steel")
		b.add_ramp(Vector3(s*10,0,0),Vector3(9,3.5,4),"-x" if s>0 else "+x")
	_ring(Vector3(0,11,0),12,false,0.2)
