extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	for s: float in BOTH:
		for t: float in BOTH:
			var base := Vector3(s*10,0,t*10)
			_block(base.x,base.z,5.6,5.6,8,"dark_steel")
			_deck(base.x,base.z,8,8,8.6)
			_ring(base+Vector3.UP*6.4,3.95,false,0.18)
			for i: int in 6:
				var at := base+Vector3(-2.0+i*0.8,0,t*2.84)
				b.add_cylinder_between(at,at+Vector3.UP*7.2,0.23,"trim_metal")
		_deck(0,s*10,12,3,5.2)
		_block(s*19,0,4,10,2.4)
		b.add_ramp(Vector3(s*10,0,0),Vector3(4,3,11),"+z" if s>0 else "-z")
		b.add_box(Vector3(s*3.0,0.012,0),Vector3(1.2,0.018,54),"strip_cyan",false,false)
	_block(0,0,3,3,2.5)
