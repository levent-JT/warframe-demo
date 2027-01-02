extends RefCounted

const Zone = preload("res://scripts/world/safe_zone.gd")
const INK := Color("071925e6")
const MINT := Color("66f8ce")
const AMBER := Color("ffda82")
const DANGER := Color("ff707b")

# A heading-relative pointer remains readable when the safe area is off-map.
static func draw(canvas: Control, font: Font, player: PlayerController, zone: Zone, respawn_flash: float, anchor: Vector2) -> void:
	var offset := zone.center - player.global_position
	var bearing := Vector2(offset.dot(player.get_horizontal_right()), -offset.dot(player.get_horizontal_forward()))
	var distance := bearing.length()
	var margin := Zone.RADIUS - distance
	var outside := zone.outside(player.global_position)
	var near_edge := margin <= 6.0
	var tint := DANGER if outside else (AMBER if near_edge else MINT)
	var center := anchor + Vector2(23, 18)
	var label := "毒圈失血" if outside else ("接近边界" if near_edge else "安全区内")
	var meters := ceili(absf(margin)) if outside else floori(maxf(0, margin))
	var detail := ("回圈 %d m" if outside else "距边界 %d m") % meters
	if respawn_flash > 0.0 and not outside:
		label = "已在圈内重生"
		detail = "上次死于毒圈"
	canvas.draw_rect(Rect2(anchor, Vector2(214,36)), INK)
	canvas.draw_rect(Rect2(anchor, Vector2(3,36)), tint)
	canvas.draw_circle(center, 12.5, Color(tint, 0.075))
	canvas.draw_arc(center, 12.5, 0, TAU, 36, Color(tint, 0.42), 1.2, true)
	if distance > 0.5:
		var forward := bearing / distance
		var right := forward.orthogonal()
		canvas.draw_colored_polygon(PackedVector2Array([
			center + forward*8, center - forward*6 + right*5,
			center - forward*3, center - forward*6 - right*5]), tint)
	else:
		canvas.draw_circle(center, 4.0, tint)
	canvas.draw_string(font, anchor+Vector2(43,23), label, HORIZONTAL_ALIGNMENT_LEFT, 83, 13, tint)
	canvas.draw_string(font, anchor+Vector2(122,23), detail, HORIZONTAL_ALIGNMENT_RIGHT, 82, 12, Color("edf5fa"))
	if outside:
		var warning := Vector2(roundf(canvas.size.x*0.5), roundf(canvas.size.y*0.72))
		canvas.draw_rect(Rect2(warning-Vector2(107,18),Vector2(214,36)),Color("431121e6"))
		canvas.draw_string(font, warning+Vector2(-107,6), "圈外   −%d 生命/秒   立即回圈" % Zone.DPS, HORIZONTAL_ALIGNMENT_CENTER, 214, 15, Color("ffe5df"))
