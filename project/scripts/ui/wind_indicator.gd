extends RefCounted

const Wind = preload("res://scripts/world/wind_chant.gd")
const TEAL := Color("80f4da")
const INK := Color("091c24dc")

static func draw(canvas: Control, font: Font, player: PlayerController, top: float) -> void:
	var wind := player.movement.wind
	if not wind or not wind.active: return
	var target := wind.center - player.global_position
	var flat := Vector2(target.dot(player.get_horizontal_right()), -target.dot(player.get_horizontal_forward()))
	var distance := flat.length()
	var width := 318.0
	var anchor := Vector2(roundf((canvas.size.x - width)*0.5), top)
	var panel := Rect2(anchor, Vector2(width, 48))
	var remain := Wind.TOTAL-wind.age if wind.pulling else Wind.WARNING-wind.age
	var fraction := remain / (Wind.DURATION if wind.pulling else Wind.WARNING)
	var accent := TEAL if wind.pulling else Color("ffe2ac")
	canvas.draw_rect(panel, INK)
	canvas.draw_rect(Rect2(panel.position, Vector2(width*fraction, 2)), accent)
	var eye := anchor + Vector2(27,25)
	canvas.draw_arc(eye, 15.0, 0, TAU, 40, Color(accent, 0.45), 1.0, true)
	if distance > 1.0:
		var direction := flat / distance
		var side := direction.orthogonal()
		canvas.draw_colored_polygon(PackedVector2Array([
			eye+direction*11.0, eye-direction*7.0+side*7.0, eye-direction*3.0, eye-direction*7.0-side*7.0]), accent)
	else:
		canvas.draw_circle(eye, 5, accent)
	canvas.draw_string(font, anchor+Vector2(53,31), "风神的吟唱", HORIZONTAL_ALIGNMENT_LEFT, 105, 17, accent)
	var details := "距风眼 %d m" % roundi(distance) if wind.pulling else "风暴将至"
	canvas.draw_string(font, anchor+Vector2(150,30), details, HORIZONTAL_ALIGNMENT_CENTER, 104, 14, Color("e5f2f5"))
	canvas.draw_string(font, anchor+Vector2(254,30), "%.1f s" % remain, HORIZONTAL_ALIGNMENT_CENTER, 57, 14, accent)
	if not wind.pulling:
		var call := anchor+Vector2(0,75)
		canvas.draw_string_outline(font, call, Wind.CALL, HORIZONTAL_ALIGNMENT_CENTER, width, 19, 5, Color("061c23cc"))
		canvas.draw_string(font, call, Wind.CALL, HORIZONTAL_ALIGNMENT_CENTER, width, 19, Color.WHITE)
