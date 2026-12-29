extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_layout() -> void:
	for row: int in range(-2,3):
		var x := row*7.2
		for col: int in range(-2,3):
			if (row+col)%3==0:
				continue
			var h := 2.0 + ((row*3+col*5+20)%8)
			_block(x+col, col*7.3, 3,4.5,h,"concrete")
			_deck(x+col,col*7.3,4.2,5.3,h+0.62)
	for s: float in BOTH:
		b.add_ramp(Vector3(s*19.6,0,0),Vector3(4,5,13),"+z" if s>0 else "-z")
