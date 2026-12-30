class_name HudStyles
extends RefCounted

# THE FINALS / Fortnite inspired minimalist HUD design tokens,
# disciplined surface styles, typography helpers, and concise state labels.

# Core Brand & Signal Palette
const ACCENT_CRIMSON := Color(0.902, 0.141, 0.251)       # #E62440 Signature Crimson
const ACCENT_CRIMSON_HOVER := Color(0.960, 0.220, 0.330)
const ACCENT_CRIMSON_PRESS := Color(0.750, 0.100, 0.195)
const ACCENT_GOLD := Color(0.969, 0.776, 0.086)          # #F7C616 Championship Gold
const ACCENT_CYAN := Color(0.149, 0.722, 0.949)          # #26B8F2 Parkour / Air-Glide Cyan

const TEXT_PRIMARY := Color(0.965, 0.973, 0.984)         # #F6F8FB Crisp White
const TEXT_SOFT := Color(0.84, 0.88, 0.93)
const TEXT_MUTED := Color(0.62, 0.67, 0.75)

# Menu / Overlay Brand Palette (shared across StartOverlay, OfflineMapPanel, LoadoutPanel, RespawnOverlay)
const MENU_INK := Color("101722")
const MENU_ICE := Color("73ebea")
const MENU_ICE_HOVER := Color("acfdf1")
const MENU_ICE_PRESS := Color("5dcece")
const MENU_PALE := Color("b9c9da")
const MENU_GOLD := Color("ffd45c")
const MENU_MUTED := Color("6e7d8f")
const MENU_CRIMSON := Color("ff5d6c")
const MENU_MINT := Color("59f2a8")

# Disciplined Translucent Slate Surfaces
const GLASS_BG := Color(0.08, 0.10, 0.14, 0.72)
const GLASS_BG_SUBTLE := Color(0.08, 0.10, 0.14, 0.58)
const GLASS_BG_SOLID := Color(0.07, 0.09, 0.13, 0.95)
const GLASS_BORDER := Color(1.0, 1.0, 1.0, 0.14)
const GLASS_BORDER_STRONG := Color(1.0, 1.0, 1.0, 0.24)
const BTN_GLASS_BG := Color(0.14, 0.17, 0.23, 0.86)
const BTN_GLASS_HOVER := Color(0.20, 0.24, 0.32, 0.94)
const BTN_GLASS_PRESS := Color(0.10, 0.13, 0.18, 0.96)
const SHADOW_DARK := Color(0.03, 0.05, 0.08, 0.84)
const OVERLAY_BG := Color(0.04, 0.06, 0.09, 0.72)

# Backward-compatible aliases
const ACCENT_AMBER := ACCENT_GOLD
const ACCENT_AMBER_BORDER := ACCENT_CRIMSON
const ACCENT_CYAN_BRIGHT := ACCENT_CYAN
const DANGER_RED := ACCENT_CRIMSON
const GOLD_CRIT := ACCENT_GOLD
const PANEL_BG_HUD := GLASS_BG
const PANEL_BG_CARD := GLASS_BG
const PANEL_BG_SOLID := GLASS_BG_SOLID

const STATE_INFO := {
	"IDLE": ["", TEXT_MUTED],
	"RUN": ["", TEXT_SOFT],
	"SPRINT": ["SPRINT", TEXT_PRIMARY],
	"CROUCH": ["CROUCH", TEXT_SOFT],
	"SLIDE": ["SLIDE · 滑铲", ACCENT_CYAN],
	"AIR_SLIDE": ["AIR SLIDE · 空中滑铲", ACCENT_CYAN],
	"AIR": ["AIRBORNE", TEXT_SOFT],
	"BULLET_JUMP": ["BULLET JUMP · 子弹跳", ACCENT_CYAN],
	"DOUBLE_JUMP": ["DOUBLE JUMP · 二段跳", ACCENT_CYAN],
	"ROLL": ["ROLL · 翻滚", ACCENT_GOLD],
	"GLIDE_ROLL": ["GLIDE ROLL · 滑翔翻滚", ACCENT_CYAN],
	"BACKFLIP": ["BACKFLIP · 后空翻", ACCENT_GOLD],
	"SIDE_ROLL": ["SIDE ROLL · 侧翻闪避", ACCENT_GOLD],
	"MANTLE": ["VAULT · 自动翻越", ACCENT_CYAN],
	"WALL_HOP": ["WALL HOP · 蹬墙跳", ACCENT_GOLD],
	"WALL_LATCH": ["WALL LATCH · 贴墙吸附", ACCENT_GOLD],
	"AIM_GLIDE": ["AIM GLIDE · 滞空滑翔", ACCENT_CYAN],
	"HARD_LAND": ["HARD LAND · 滑铲/翻滚取消", ACCENT_CRIMSON],
}

const COMBAT_LABELS := {
	"MELEE_1": "SLASH I · 疾刺",
	"MELEE_2": "SLASH II · 反手斩",
	"MELEE_3": "HEAVY THRUST · 回旋重刺",
	"MELEE_SPIN": "SPIN SLASH · 旋风斩",
	"MELEE_AIR": "AIR SLASH · 空中定向斩",
	"MELEE_AIR_2": "AIR SLASH II · 空中反斩",
	"MELEE_WALL": "WALL ATTACK · 贴墙飞扑斩",
	"MELEE_SLAM_DIVE": "GROUND SLAM · 定向下砸",
	"MELEE_SLAM_RECOVERY": "SLAM IMPACT · 震地冲击",
}

const GUN_BUTT_LABELS := {
	"MELEE_1": "GUN BUTT · 枪托砸击",
	"MELEE_2": "GUN BUTT · 反手枪托",
	"MELEE_3": "GUN BUTT · 重推撞击",
	"MELEE_SPIN": "BUTT SWEEP · 滑铲枪托扫",
	"MELEE_AIR": "AIR BUTT · 空中枪托",
	"MELEE_AIR_2": "AIR BUTT · 空中反砸",
	"MELEE_WALL": "WALL BASH · 贴墙枪托撞",
	"MELEE_SLAM_DIVE": "BUTT SLAM · 枪托砸地",
	"MELEE_SLAM_RECOVERY": "SLAM STIFF · 枪托硬直",
}

static func make_pill_style(
	bg: Color = GLASS_BG,
	border_col: Color = GLASS_BORDER,
	radius: int = 7,
	pad_h: int = 12,
	pad_v: int = 6,
	left_accent: int = 0,
	right_accent: int = 0,
	accent_col: Color = Color(0, 0, 0, 0)
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	if left_accent > 0:
		sb.border_width_left = left_accent
		if accent_col.a > 0.0:
			sb.border_color = accent_col
	elif right_accent > 0:
		sb.border_width_right = right_accent
		if accent_col.a > 0.0:
			sb.border_color = accent_col
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	return sb

static func make_box_style(
	bg: Color,
	border_col: Color = GLASS_BORDER,
	left_w: int = 0,
	all_w: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	if all_w > 0:
		sb.border_width_left = all_w
		sb.border_width_right = all_w
		sb.border_width_top = all_w
		sb.border_width_bottom = all_w
	if left_w > 0:
		sb.border_width_left = left_w
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func make_button_style(
	bg: Color,
	radius: int = 6,
	border_col: Color = Color(0, 0, 0, 0),
	pad_h: int = 12,
	pad_v: int = 6
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border_col.a > 0.0:
		sb.border_color = border_col
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_top = 1
		sb.border_width_bottom = 1
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func style_button(
	btn: Button,
	normal_bg: Color,
	hover_bg: Color,
	press_bg: Color,
	text_col: Color,
	radius: int = 6,
	border_col: Color = Color(0, 0, 0, 0)
) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, radius, border_col))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, radius, border_col))
	btn.add_theme_stylebox_override("pressed", make_button_style(press_bg, radius, border_col))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, radius, GLASS_BORDER_STRONG))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)

static func make_label(
	text: String,
	font_size: int,
	color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	with_shadow: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if with_shadow:
		lbl.add_theme_color_override("font_shadow_color", SHADOW_DARK)
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 1)
		lbl.add_theme_constant_override("shadow_outline_size", 2)
	return lbl

static func make_bar(w: int, h: int, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(w, h)
	r.color = col
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r

static func make_menu_button(parent: Control, caption: String, h: int, font_sz: int = 14) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", font_sz)
	style_menu_button(b, false)
	parent.add_child(b)
	return b

static func style_menu_button(b: Button, selected: bool, gold_outline: bool = false, pad_h: int = 10) -> void:
	var pad_v := 2 if b.custom_minimum_size.y <= 32 else (3 if b.custom_minimum_size.y <= 38 else 6)
	var border := MENU_ICE if selected else (MENU_GOLD if gold_outline else Color("354154"))
	var bg := Color("183f49") if selected else Color("1d293a")
	var txt := MENU_ICE if selected else (MENU_GOLD if gold_outline else Color.WHITE)
	b.add_theme_stylebox_override("normal", make_button_style(bg, 5, border, pad_h, pad_v))
	b.add_theme_stylebox_override("hover", make_button_style(Color("285262"), 5, border, pad_h, pad_v))
	b.add_theme_stylebox_override("pressed", make_button_style(Color("29606b"), 5, border, pad_h, pad_v))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", txt)
	b.add_theme_color_override("font_hover_color", txt)
	b.add_theme_color_override("font_pressed_color", txt)

static func style_primary_cta(b: Button, radius: int = 6) -> void:
	style_button(b, MENU_ICE, MENU_ICE_HOVER, MENU_ICE_PRESS, MENU_INK, radius)

static func style_crimson_toggle(b: Button, selected: bool, radius: int = 5) -> void:
	if selected:
		style_button(b, ACCENT_CRIMSON, ACCENT_CRIMSON_HOVER, ACCENT_CRIMSON_PRESS, TEXT_PRIMARY, radius)
	else:
		style_button(b, BTN_GLASS_BG, BTN_GLASS_HOVER, BTN_GLASS_PRESS, TEXT_SOFT, radius, GLASS_BORDER)
