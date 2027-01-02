extends RefCounted

# Custom centre marks share the exact same axes in the selector and in the
# magnified scope. The scope mask, ballistics and zoom stay with the game.
const AXES := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const OUTLINE := Color(0.012, 0.020, 0.028, 0.84)

static func draw(canvas: Control, c: Vector2, radius: float, item: Dictionary) -> void:
	var col: Color = item.color
	var shape: String = item.shape
	var r: float = radius * item.size
	var w: float = maxf(1.0, r * 0.057 * item.thickness)
	var dot := maxf(1.3, r * (0.090 if shape == "dot" else 0.055) * item.thickness)
	if shape == "texture":
		canvas.draw_texture_rect(item.texture, Rect2(c-Vector2.ONE*r, Vector2.ONE*r*2.0), false, col)
	elif shape != "dot":
		for outline in [true, false]:
			var ink := OUTLINE if outline else col
			var width := w + (1.55 if outline else 0.0)
			match shape:
				"ring":
					canvas.draw_arc(c, 0.78*r, 0, TAU, 72, ink, width, true)
					for axis: Vector2 in AXES:
						canvas.draw_line(c+axis*r*0.6, c+axis*r, ink, width, true)
				"bracket":
					for angle: float in [0.0, PI]:
						canvas.draw_arc(c, r*0.65, angle-0.4, angle+0.4, 16, ink, width, true)
					for side: float in [-1.0, 1.0]:
						canvas.draw_line(c+Vector2(0,0.35)*r, c+Vector2(side*0.22,0.57)*r, ink, width, true)
				"chevron":
					for side: float in [-1.0, 1.0]:
						canvas.draw_line(c, c+Vector2(side,1)*r*0.38, ink, width, true)
						canvas.draw_line(c+Vector2(side*0.55,0)*r, c+Vector2(side,0)*r, ink, width, true)
				"cross":
					for axis: Vector2 in AXES:
						canvas.draw_line(c+axis*r*0.24, c+axis*r, ink, width, true)
				"diamond":
					for axis: Vector2 in AXES:
						var middle := c + axis * r * 0.83
						var edge := c + axis * r * 0.51
						for side: float in [-1.0, 1.0]:
							canvas.draw_line(middle, edge+axis.orthogonal()*r*side*0.32, ink, width, true)
	canvas.draw_circle(c, dot+0.9, OUTLINE, true, -1.0, true)
	canvas.draw_circle(c, dot, col, true, -1.0, true)
