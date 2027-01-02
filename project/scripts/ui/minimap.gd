extends Control

# Heading up. The UI only receives events, never the positions of silent rivals.
const Atlas = preload("res://scripts/ui/minimap_atlas.gd")
const Contacts = preload("res://scripts/world/radar_contacts.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const MAP_SHADER = preload("res://shaders/minimap.gdshader")
const REACH := 60.0
const RADIUS := 100.0
const CENTER := Vector2(112, 112)
const CORNER := Vector2(18, 56)
const FOOT := CORNER + Vector2(5, CENTER.y * 2 + 3)
const INK := Color("061422")
const CYAN := Color("68eaff")
const MINT := Color("60f8c6")
const RED := Color("ff334b")
const WIND := Color("ffe3a0")
const ELEVATION := 4.0

var _font: Font
var _sheet := ShaderMaterial.new()
var _id := -1
var _origin := Vector3.ZERO
var _right := Vector3.RIGHT
var _down := Vector3.BACK
var _marks: Contacts
var _self_slot := 0
var _has_zone := false
var _zone_center := Vector3.ZERO
var _storm := false
var _eye := Vector3.ZERO
var _cone := -1.0

func setup(font: Font) -> void:
	_font = font
	name = "Minimap"
	mouse_filter = MOUSE_FILTER_IGNORE
	position = CORNER
	size = CENTER * 2.0
	_sheet.shader = MAP_SHADER
	_sheet.set_shader_parameter(&"reach", REACH)
	_sheet.set_shader_parameter(&"radius_fraction", RADIUS / CENTER.x)
	var chart := ColorRect.new()
	chart.size = size
	chart.mouse_filter = MOUSE_FILTER_IGNORE
	chart.show_behind_parent = true
	chart.material = _sheet
	add_child(chart)
	hide()

func select_map(id: int) -> void:
	if _id == id: return
	hide()
	_marks = null
	var data := Atlas.get_map(id)
	if data.is_empty():
		_id = -1
		return
	_id = id
	var rect: Rect2 = data.bounds
	_sheet.set_shader_parameter(&"atlas", data.texture)
	_sheet.set_shader_parameter(&"bounds", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))

func present(player: PlayerController, zone: Zone, marks: Contacts, own_slot: int) -> void:
	if _id < 0: return
	_origin = player.global_position
	_right = player.get_horizontal_right()
	_down = -player.get_horizontal_forward()
	_marks = marks
	_self_slot = own_slot
	_has_zone = zone != null
	var circle := Vector3.ZERO
	if _has_zone:
		_zone_center = zone.center
		circle = Vector3(zone.center.x, zone.center.z, Zone.RADIUS)
	var wind := player.movement.wind
	_storm = wind != null and wind.active
	if _storm: _eye = wind.center
	_sheet.set_shader_parameter(&"axes", Vector4(_right.x, _right.z, _down.x, _down.z))
	_sheet.set_shader_parameter(&"origin", Vector2(_origin.x, _origin.z))
	_sheet.set_shader_parameter(&"safe_area", circle)
	var viewport := get_viewport_rect().size
	var fov := atan(tan(deg_to_rad(player.camera.fov) * 0.5) * viewport.aspect())
	if absf(fov - _cone) > 0.001:
		_cone = fov
		_sheet.set_shader_parameter(&"cone_cos", cos(fov))
	show()
	queue_redraw()

func offset_to(point: Vector3) -> Vector2:
	var delta := point - _origin
	return Vector2(delta.dot(_right),delta.dot(_down)) * (RADIUS / REACH)

func _draw() -> void:
	if _id < 0: return
	# The compass follows the map, while the player's arrow points up.
	var north := Vector2(-_right.z, -_down.z)
	var pole := CENTER + north * (RADIUS + 4.0)
	draw_arc(CENTER, RADIUS+3, -PI*0.5-0.125, -PI*0.5+0.125, 16, CYAN, 2.0, true)
	for i in 12:
		var dir := north.rotated(TAU * i / 12.0)
		draw_line(CENTER+dir*(RADIUS-4),CENTER+dir*RADIUS,Color("ceedffac"),1.0,true)
	draw_circle(pole, 9.2, INK, true, -1, true)
	draw_string(_font, pole+Vector2(-9,4), "N", HORIZONTAL_ALIGNMENT_CENTER, 18, 12, Color.WHITE)
	# The scale bar spans one grid cell.
	var bar := Vector2(10, 215)
	var end := bar + Vector2.RIGHT * (RADIUS * 20.0 / REACH)
	draw_string_outline(_font, bar+Vector2(0,-7), "20 m", HORIZONTAL_ALIGNMENT_CENTER, 34, 11, 3, INK)
	draw_string(_font, bar+Vector2(0,-7), "20 m", HORIZONTAL_ALIGNMENT_CENTER, 34, 11, Color.WHITE)
	var line := PackedVector2Array([bar+Vector2.UP*4,bar,end,end+Vector2.UP*4])
	draw_polyline(line, INK, 3.5, true)
	draw_polyline(line, Color.WHITE, 1.5, true)
	if _has_zone:
		var target := offset_to(_zone_center)
		if target.length_squared() > 180.0:
			var at := CENTER + target.limit_length(RADIUS - 7)
			draw_arc(at, 4.5, 0, TAU, 20, INK, 3.2, true)
			draw_arc(at, 4.5, 0, TAU, 20, MINT, 1.7, true)
			draw_circle(at, 1.25, MINT)
	if _storm:
		var eye := CENTER + offset_to(_eye).limit_length(RADIUS-11)
		draw_circle(eye, 8.0, INK, true, -1, true)
		draw_arc(eye, 5.0, -0.5, 4.65, 20, WIND, 2.0, true)
		draw_circle(eye, 1.8, WIND)
	_arrow(CENTER, Vector2.UP, 11.5, INK)
	_arrow(CENTER, Vector2.UP, 8.7, CYAN)
	if not _marks: return
	for slot: int in _marks.marks:
		if slot == _self_slot: continue
		var mark: Dictionary = _marks.marks[slot]
		_contact(mark.position, mark.remaining)

func _arrow(at: Vector2, dir: Vector2, scale_px: float, tint: Color) -> void:
	var front := dir * scale_px
	var side := front.orthogonal() * 0.74
	draw_colored_polygon(PackedVector2Array([at+front, at-front*0.75+side, at-front*0.35, at-front*0.75-side]),tint)

func _contact(point: Vector3, remaining: float) -> void:
	var delta := offset_to(point)
	var far := delta.length_squared() > RADIUS * RADIUS
	var at := CENTER + delta
	if far:
		var dir := delta.normalized()
		at = CENTER + dir * (RADIUS-9.0)
		var tip := at + dir * 9.0
		_arrow(tip, dir, 6.5, INK)
		_arrow(tip, dir, 4.8, RED)
	var age := Contacts.DURATION - remaining
	if age < 0.40:
		var pulse := age / 0.40
		draw_arc(at, 7.5+7.5*pulse, 0, TAU, 26, Color(RED,1.0-pulse), 1.8, true)
	draw_circle(at, 6.2, INK, true, -1, true)
	draw_circle(at, 4.9, RED, true, -1, true)
	draw_circle(at, 2.25, Color("ff8792"), true, -1, true)
	if absf(point.y - _origin.y) >= ELEVATION:
		var above := signf(_origin.y - point.y)
		var tip := at + Vector2(0,above*11.5)
		var chevron := PackedVector2Array([tip+Vector2(-4,-above*3),tip,tip+Vector2(4,-above*3)])
		draw_polyline(chevron, INK, 4.3, true)
		draw_polyline(chevron, Color("ff6677"), 2.1, true)
