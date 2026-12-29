extends RefCounted

const CARDINALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

static func draw(canvas: Control, c: Vector2) -> void:
	var size := canvas.size
	var radius: float = size.y * 0.44
	canvas.draw_arc(c, radius + size.x * 0.5, 0.0, TAU, 128, Color(0.003, 0.009, 0.018, 0.92), size.x)
	for dir: Vector2 in CARDINALS:
		canvas.draw_line(c + dir * 5.0, c + dir * radius, Color(0.05, 0.08, 0.11), 1.5, true)
		for i: int in range(1, 7):
			var p: Vector2 = c + dir * (float(i) * radius / 9.0)
			canvas.draw_line(p - dir.orthogonal() * 4.0, p + dir.orthogonal() * 4.0, Color.BLACK, 1.5)
	canvas.draw_circle(c, 2.2, Color.ORANGE_RED)
