extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	_block(0,0,8,8,9,"steel")
	for i: int in 6:
		_ring(Vector3(0,2.0+i*1.54,0),5.67,false,0.21)
	for s: float in BOTH:
		_block(s*12,0,2,16,3.6,"wall_grip")
		_block(0,s*12,16,2,3.6,"wall_grip")
		for t: float in BOTH:
			_deck(s*9,t*9,6,6,5.8)
			_block(s*16,t*14,4,4,2.8)
			_deck(s*5,t*5,4,4,8.8)
		_deck(s*18,0,5,12,6.7)
