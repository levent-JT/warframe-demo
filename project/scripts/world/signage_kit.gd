class_name SignageKit
extends RefCounted

# Sleek THE FINALS supergraphic architectural signage:
# Minimalist cantilevered white-or-charcoal panels on slim twin posts with bold oversized
# colored sector badges (01..05 in Crimson #E62440 or Gold #F7C616) and crisp Label3D text.

var _b: MeshBatcher
var _font: Font

func setup(batcher: MeshBatcher, sign_font: Font) -> void:
	_b = batcher
	_font = sign_font

func add_sector_sign(
	pos: Vector3,
	rot_y_deg: float,
	sector_num: String,
	title: String,
	cue: String,
	badge_mat: String = "accent_red",
	ground_y: float = 0.0,
	portal_span: float = 0.0,
	dark_theme: bool = true
) -> void:
	var sign_w := 7.45
	var sign_h := 1.92
	var badge_w := 1.54
	var rot_rad := deg_to_rad(rot_y_deg)
	var b := Basis(Vector3.UP, rot_rad)
	var right := b.x
	var fwd := b.z

	# Sleek twin matte-charcoal architectural stanchion posts + flush aluminum foot flanges
	var half_post := portal_span * 0.5 if portal_span > 0.5 else (sign_w * 0.5 - 0.68)
	var post_top_y := pos.y + sign_h * 0.5 + 0.04
	var post_h := maxf(0.8, post_top_y - ground_y)
	var post_cy := ground_y + post_h * 0.5

	for sx: float in [-1.0, 1.0]:
		var p_base := Vector3(pos.x, ground_y, pos.z) + right * (sx * half_post) - fwd * 0.10
		_b.add_rotated_box(Vector3(p_base.x, post_cy, p_base.z), Vector3(0.16, post_h, 0.16), Vector3(0.0, rot_y_deg, 0.0), "dark_steel", true)
		_b.add_rotated_box(p_base + Vector3(0.0, 0.03, 0.0), Vector3(0.42, 0.06, 0.42), Vector3(0.0, rot_y_deg, 0.0), "trim_metal", false)

	# Portal overhead tie beam for Sector 03 entry gantry sign
	if portal_span > 0.5:
		_b.add_rotated_box(pos - fwd * 0.10 + Vector3(0.0, sign_h * 0.5 + 0.06, 0.0), Vector3(portal_span + 0.24, 0.16, 0.18), Vector3(0.0, rot_y_deg, 0.0), "dark_steel", true)

	# Clean chamfered sign housing + crisp white/dark face + oversized colored sector badge block
	var face_mat := "sign_dark" if dark_theme else "sign_white"
	_b.add_rotated_box(pos - fwd * 0.02, Vector3(sign_w + 0.14, sign_h + 0.14, 0.16), Vector3(0.0, rot_y_deg, 0.0), "dark_steel", true)
	_b.add_rotated_box(pos + fwd * 0.03, Vector3(sign_w, sign_h, 0.12), Vector3(0.0, rot_y_deg, 0.0), face_mat, false)

	var badge_center := pos - right * (sign_w * 0.5 - badge_w * 0.5) + fwd * 0.06
	_b.add_rotated_box(badge_center, Vector3(badge_w, sign_h, 0.10), Vector3(0.0, rot_y_deg, 0.0), badge_mat, false)
	# Crisp bottom accent hairline linking badge across board
	_b.add_rotated_box(pos - Vector3(0.0, sign_h * 0.5 - 0.045, 0.0) + fwd * 0.08, Vector3(sign_w, 0.09, 0.06), Vector3(0.0, rot_y_deg, 0.0), badge_mat, false)

	# High-contrast anti-aliased Label3D typography tuned for tack-sharp readability at 15-35m
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y_deg
	_b.detail_root.add_child(holder)

	var is_gold := badge_mat == "accent_gold"
	var num_col := Color(0.08, 0.11, 0.15) if is_gold else Color(1.0, 1.0, 1.0)
	var num_outline := Color(0.99, 0.87, 0.36, 0.65) if is_gold else Color(0.28, 0.04, 0.08, 0.88)
	var title_col := Color(0.99, 0.995, 1.0) if dark_theme else Color(0.10, 0.13, 0.18)
	var cue_col := Color(0.91, 0.95, 0.99) if dark_theme else Color(0.22, 0.28, 0.36)
	var text_outline := Color(0.05, 0.07, 0.10, 0.90) if dark_theme else Color(0.94, 0.96, 0.99, 0.72)

	var num_lbl := _make_label(sector_num, 224, 0.0033, num_col, HORIZONTAL_ALIGNMENT_CENTER, num_outline)
	num_lbl.position = Vector3(-sign_w * 0.5 + badge_w * 0.5, 0.04, 0.145)
	holder.add_child(num_lbl)

	var title_lbl := _make_label(title, 168, 0.0029, title_col, HORIZONTAL_ALIGNMENT_LEFT, text_outline)
	title_lbl.position = Vector3(-sign_w * 0.5 + badge_w + 0.28, 0.33, 0.135)
	holder.add_child(title_lbl)

	var cue_lbl := _make_label(cue, 132, 0.00255, cue_col, HORIZONTAL_ALIGNMENT_LEFT, text_outline)
	cue_lbl.position = Vector3(-sign_w * 0.5 + badge_w + 0.28, -0.34, 0.135)
	holder.add_child(cue_lbl)

func add_floor_range_marker(pos: Vector3, text: String, col: Color = Color(0.26, 0.32, 0.40)) -> void:
	var lbl := _make_label(text, 184, 0.0037, col, HORIZONTAL_ALIGNMENT_CENTER, Color(0.84, 0.88, 0.93, 0.55))
	lbl.position = Vector3(pos.x, 0.024, pos.z)
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_b.detail_root.add_child(lbl)

func _make_label(
	text: String,
	font_size: int,
	pixel_size: float,
	col: Color,
	align: HorizontalAlignment,
	_outline_col: Color = Color(0.05, 0.07, 0.10, 0.88)
) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	if _font:
		lbl.font = _font
	lbl.font_size = font_size
	lbl.outline_size = 0
	lbl.pixel_size = pixel_size
	lbl.shaded = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lbl.render_priority = 2
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lbl.modulate = col
	lbl.horizontal_alignment = align
	return lbl
