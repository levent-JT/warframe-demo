extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	for lane: int in range(-2,3):
		var x := lane*8.0
		for offset: float in BOTH:
			b.add_box(Vector3(x+offset*1.65,0.02,0),Vector3(0.15,0.04,42),"steel",false)
		for j: int in range(-1,2):
			if (lane+j)%4==0:
				continue
			var z := 11*j + 2*signi(lane)
			var h := 5.6 if (lane+j)%3==0 else 2.8
			_block(x,z,4.1,7.8,h,"accent_red" if j==0 else "steel")
			for s: float in BOTH:
				for k: int in 10:
					b.add_box(Vector3(x+s*2.08,h*0.5,z-3.36+k*0.74),Vector3(0.14,h-0.65,0.16),"trim_metal",false,false)
	for z: float in BOTH:
		p.add_sky_truss_arch(0,z*9,42,10.5)
		_deck(0,z*9,24,2.4,6.9)
		_block(z*20,z*9,2,2,11)
