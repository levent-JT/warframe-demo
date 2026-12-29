extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	_block(0,0,3,3,14,"wall_grip")
	for i: int in 12:
		var angle := TAU*i/12
		var x := cos(angle)*11
		var z := sin(angle)*11
		_deck(x,z,4.8,4.8,1.4+i*1.03)
		if i%3==1:
			_block(x*1.67,z*1.67,3,3,5.6)
	for i: int in 3:
		_ring(Vector3(0,5+i*4,0),3+i*1.4,false,0.12)
	_deck(0,0,7,7,14.6)
