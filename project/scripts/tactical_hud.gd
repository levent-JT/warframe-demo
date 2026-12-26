class_name TacticalHud
extends CanvasLayer

# Native Godot 4.4 COD/Titanfall Tactical HUD + CS Sensitivity Readout + Interactive Custom Keybind UI.

signal resume_requested()
signal reset_pos_requested()
signal settings_changed()

var player: PlayerController
var config: ParkourConfig
var keybinds: KeybindManager
var tuning_open: bool = false
var awaiting_rebind_action: String = ""

var _ui_font: Font
var _ui_root: Control
var _canvas_draw: Control
var _lbl_zone: Label
var _lbl_fps: Label
var _lbl_keys_hint: Label
var _lbl_state: Label
var _lbl_speed: Label
var _speed_bar: ColorRect
var _lbl_sub: Label
var _lbl_ammo: Label
var _lbl_gun_name: Label
var _card_rifle: PanelContainer
var _card_blade: PanelContainer
var _cancel_box: VBoxContainer
var _start_overlay: ColorRect
var _lbl_start_keys: Label

var _tuning_panel: PanelContainer
var _page_tuning: VBoxContainer
var _page_keybinds: VBoxContainer
var _btn_tab_tuning: Button
var _btn_tab_keys: Button
var _lbl_cs_info: Label
var _tuning_controls: Dictionary = {}
var _rebind_buttons: Dictionary = {}

var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
var _hitmarker_headshot: bool = false
var _hit_age := 1.0
var _kill_time := 0.0
var _kill_head := false
var _cancel_life := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _cancel_slots: Array[PanelContainer] = []
var _cancel_next := 0
const DIAGONALS := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
var _speed_seeds: Array[Dictionary] = []

const STATE_INFO := {
	"IDLE": ["READY", Color(0.62, 0.68, 0.76)],
	"RUN": ["MOVE", Color(0.82, 0.86, 0.92)],
	"SPRINT": ["SPRINT", Color(0.92, 0.95, 0.99)],
	"CROUCH": ["CROUCH", Color(0.64, 0.72, 0.80)],
	"SLIDE": ["SLIDE // 滑铲", Color(0.22, 0.78, 0.98)],
	"AIR": ["AIRBORNE", Color(0.82, 0.86, 0.92)],
	"BULLET_JUMP": ["BULLET JUMP // 子弹跳", Color(0.22, 0.82, 1.0)],
	"DOUBLE_JUMP": ["DOUBLE JUMP // 二段跳", Color(0.22, 0.82, 1.0)],
	"ROLL": ["ROLL // 翻滚", Color(0.98, 0.62, 0.16)],
	"WALL_HOP": ["WALL HOP // 蹬墙跳", Color(0.98, 0.62, 0.16)],
	"WALL_LATCH": ["WALL LATCH // 贴墙吸附", Color(0.98, 0.62, 0.16)],
	"AIM_GLIDE": ["AIM GLIDE // 滞空滑翔", Color(0.22, 0.82, 1.0)],
	"HARD_LAND": ["HARD LAND (可滑铲/翻滚取消)", Color(0.96, 0.30, 0.30)],
}

func setup(p: PlayerController, cfg: ParkourConfig, kb: KeybindManager, ui_font: Font = null) -> void:
	layer = 10
	player = p
	config = cfg
	keybinds = kb
	_ui_font = ui_font if ui_font else ThemeDB.fallback_font

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = _ui_font
	_ui_root.theme = theme
	add_child(_ui_root)

	for i in 44:
		_speed_seeds.append({
			"angle": (float(i) / 44.0) * TAU + randf_range(-0.07, 0.07),
			"speed": randf_range(1.6, 4.0),
			"offset": randf(),
			"len": randf_range(0.11, 0.25),
		})

	_build_hud()
	_build_start_overlay()
	_build_tuning_panel()
	refresh_keybind_texts()

func set_start_overlay(show_overlay: bool) -> void:
	_start_overlay.visible = show_overlay
	if show_overlay:
		refresh_keybind_texts()

func set_tuning_open(open: bool) -> void:
	tuning_open = open
	awaiting_rebind_action = ""
	_tuning_panel.visible = open
	if open:
		_sync_tuning_ui()
		_sync_rebind_buttons()

func try_capture_rebind(event: InputEvent) -> bool:
	if awaiting_rebind_action == "":
		return false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return true
		if ke.physical_keycode == KEY_ESCAPE:
			awaiting_rebind_action = ""
			_sync_rebind_buttons()
			return true
		if ke.physical_keycode == KEY_TAB:
			return true
		keybinds.set_binding(awaiting_rebind_action, "key", ke.physical_keycode)
		awaiting_rebind_action = ""
		_sync_rebind_buttons()
		refresh_keybind_texts()
		settings_changed.emit()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return true
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return true
		keybinds.set_binding(awaiting_rebind_action, "mouse", mb.button_index)
		awaiting_rebind_action = ""
		_sync_rebind_buttons()
		refresh_keybind_texts()
		settings_changed.emit()
		return true
	return false

func trigger_hitmarker(killed: bool, is_headshot: bool) -> void:
	_hitmarker_timer = 0.24 if (killed or is_headshot) else 0.13
	_hit_age = 0.0
	if killed:
		_kill_time = 0.58
		_kill_head = is_headshot
	_hitmarker_kill = killed
	_hitmarker_headshot = is_headshot

func push_cancel_event(from_s: String, to_s: String, speed: float) -> void:
	var idx := _cancel_next
	_cancel_next = (idx + 1) % _cancel_slots.size()
	var panel := _cancel_slots[idx]
	_cancel_life[idx] = 1.75
	panel.visible = true
	panel.modulate.a = 1.0
	_cancel_box.move_child(panel, 0)
	var label := panel.get_child(0) as Label
	label.text = "CANCEL  %s  →  %s   [%.1f m/s]" % [from_s, to_s, speed]

func _build_cancel_slot() -> void:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.14, 0.86)
	sb.border_width_left = 3
	sb.border_color = Color(0.96, 0.62, 0.18)
	sb.content_margin_left = 10; sb.content_margin_right = 12
	sb.content_margin_top = 4; sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	panel.add_child(lbl)

	_cancel_box.add_child(panel)
	panel.visible = false
	_cancel_slots.append(panel)

func refresh_keybind_texts() -> void:
	var k_sl := keybinds.get_binding_label("crouch_slide")
	var k_jp := keybinds.get_binding_label("jump")
	var k_rl := keybinds.get_binding_label("roll")
	var k_sp := keybinds.get_binding_label("sprint")
	var k_me := keybinds.get_binding_label("melee")
	var k_fr := keybinds.get_binding_label("fire")
	var k_am := keybinds.get_binding_label("aim")
	var k_rd := keybinds.get_binding_label("reload")
	var k_as := keybinds.get_binding_label("toggle_autosprint")
	var k_rs := keybinds.get_binding_label("reset_pos")
	var k_w1 := keybinds.get_binding_label("weapon_1")
	var k_w2 := keybinds.get_binding_label("weapon_2")
	var k_w3 := keybinds.get_binding_label("weapon_3")

	_lbl_keys_hint.text = "%s 蹲下/滑铲 · %s+%s 子弹跳 · %s 翻滚\n%s 跳/二段/蹬墙 · %s 冲刺 (%s 自动) · %s 滑翔/贴墙\n%s 近战/旋风斩/下砸 · %s 射击 · %s 换弹 · %s/%s/%s 切枪\nTab 手感/CS灵敏度/自定义按键 · %s 回出生点" % [
		k_sl, k_sl, k_jp, k_rl, k_jp, k_sp, k_as, k_am, k_me, k_fr, k_rd, k_w1, k_w2, k_w3, k_rs
	]

	_lbl_start_keys.text = "\n• [%s]  蹲下 / 滑铲（落地前按住可吞掉重落地硬直）\n• [%s + %s]  子弹跳（沿准星三维爆发，地面低头垂直冲天）\n• [%s]  翻滚（地面 / 空中 0 延迟瞬发，随时打断一切动作）\n• [%s]  跳跃 / 二段跳 / 贴墙按住连续蹬墙（自动刷新空中次数）\n• [%s]  开镜 / 滞空滑翔（CS 标准开镜倍率）/ 贴墙吸附\n• [%s] 近战长刀（三连/旋风/下砸）· [%s] 开火 · [%s] 换弹 · [%s/%s/%s/滚轮] 切枪\n• [Tab] 打开调参台 & 自定义按键（支持鼠标侧键，自动保存）\n" % [
		k_sl, k_sl, k_jp, k_rl, k_jp, k_am, k_me, k_fr, k_rd, k_w1, k_w2, k_w3
	]

func _make_box_style(bg: Color, border_col: Color = Color(0, 0, 0, 0), left_w: int = 0, all_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_col
	if all_w > 0:
		sb.border_width_left = all_w; sb.border_width_right = all_w
		sb.border_width_top = all_w; sb.border_width_bottom = all_w
	if left_w > 0:
		sb.border_width_left = left_w
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	return sb

func _build_hud() -> void:
	_canvas_draw = Control.new()
	_canvas_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas_draw.draw.connect(_on_hud_draw)
	_ui_root.add_child(_canvas_draw)

	# Top-left telemetry with sleek dark tactical backdrop (crisp over bright HDRI sky!)
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(20, 18)
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.10, 0.68), Color(0.96, 0.62, 0.18, 0.90), 3, 0))
	_ui_root.add_child(tl_panel)

	var tl := VBoxContainer.new()
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_panel.add_child(tl)

	var brand := Label.new()
	brand.text = "[NATIVE]  WARGAME // PARKOUR 2.0 FPS"
	brand.add_theme_font_size_override("font_size", 15)
	brand.add_theme_color_override("font_color", Color(0.98, 0.65, 0.20))
	tl.add_child(brand)

	_lbl_zone = Label.new()
	_lbl_zone.text = "SECTOR 01"
	_lbl_zone.add_theme_font_size_override("font_size", 13)
	_lbl_zone.add_theme_color_override("font_color", Color(0.26, 0.82, 0.98))
	tl.add_child(_lbl_zone)

	_lbl_fps = Label.new()
	_lbl_fps.text = "60 FPS · 120HZ PHYS"
	_lbl_fps.add_theme_font_size_override("font_size", 12)
	_lbl_fps.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82, 0.85))
	tl.add_child(_lbl_fps)

	# Top-right live keybind reminder
	var tr_panel := PanelContainer.new()
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -430
	tr_panel.offset_top = 18
	tr_panel.offset_right = -20
	tr_panel.offset_bottom = 138
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr_sb := _make_box_style(Color(0.05, 0.07, 0.10, 0.64), Color(0.96, 0.62, 0.18, 0.85))
	tr_sb.border_width_right = 3
	tr_panel.add_theme_stylebox_override("panel", tr_sb)
	_ui_root.add_child(tr_panel)

	_lbl_keys_hint = Label.new()
	_lbl_keys_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_keys_hint.add_theme_font_size_override("font_size", 12)
	_lbl_keys_hint.add_theme_color_override("font_color", Color(0.86, 0.90, 0.95))
	tr_panel.add_child(_lbl_keys_hint)

	# Bottom-left Cancel Telemetry Feed
	_cancel_box = VBoxContainer.new()
	_cancel_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_cancel_box.offset_left = 24; _cancel_box.offset_top = -230
	_cancel_box.offset_right = 460; _cancel_box.offset_bottom = -85
	_cancel_box.alignment = BoxContainer.ALIGNMENT_END
	_cancel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_cancel_box)
	for i in 4:
		_build_cancel_slot()

	# Bottom-center State & Speedometer
	var bc := VBoxContainer.new()
	bc.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc.offset_left = -190; bc.offset_right = 190
	bc.offset_top = -114; bc.offset_bottom = -18
	bc.alignment = BoxContainer.ALIGNMENT_CENTER
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(bc)

	_lbl_state = Label.new()
	_lbl_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_state.text = "READY"
	_lbl_state.add_theme_font_size_override("font_size", 13)
	bc.add_child(_lbl_state)

	_lbl_speed = Label.new()
	_lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_speed.text = "0.0 m/s"
	_lbl_speed.add_theme_font_size_override("font_size", 32)
	_lbl_speed.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	bc.add_child(_lbl_speed)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(240, 5)
	bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar_bg.color = Color(1, 1, 1, 0.16)
	bc.add_child(bar_bg)

	_speed_bar = ColorRect.new()
	_speed_bar.size = Vector2(0, 5)
	_speed_bar.color = Color(0.22, 0.80, 1.0)
	bar_bg.add_child(_speed_bar)

	_lbl_sub = Label.new()
	_lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_sub.add_theme_font_size_override("font_size", 12)
	_lbl_sub.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82))
	bc.add_child(_lbl_sub)

	# Bottom-right weapon & ammo cards
	var br := HBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_left = -355; br.offset_top = -84
	br.offset_right = -22; br.offset_bottom = -20
	br.add_theme_constant_override("separation", 10)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(br)

	_card_rifle = PanelContainer.new()
	_card_rifle.custom_minimum_size = Vector2(182, 60)
	_card_rifle.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.12, 0.76), Color(0.22, 0.80, 1.0, 0.55), 0, 1))
	var rvb := VBoxContainer.new()
	_card_rifle.add_child(rvb)
	_lbl_gun_name = Label.new()
	_lbl_gun_name.text = "1 // MK-18 突击卡宾"
	_lbl_gun_name.add_theme_font_size_override("font_size", 11)
	_lbl_gun_name.add_theme_color_override("font_color", Color(0.66, 0.76, 0.86))
	_lbl_ammo = Label.new()
	_lbl_ammo.text = "30 / ∞"
	_lbl_ammo.add_theme_font_size_override("font_size", 20)
	_lbl_ammo.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	rvb.add_child(_lbl_gun_name)
	rvb.add_child(_lbl_ammo)
	br.add_child(_card_rifle)

	_card_blade = PanelContainer.new()
	_card_blade.custom_minimum_size = Vector2(138, 60)
	_card_blade.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.12, 0.76), Color(0.98, 0.62, 0.16, 0.55), 0, 1))
	var bvb := VBoxContainer.new()
	_card_blade.add_child(bvb)
	var b1 := Label.new(); b1.text = "HF-KATANA"
	b1.add_theme_font_size_override("font_size", 11)
	b1.add_theme_color_override("font_color", Color(0.98, 0.66, 0.22))
	var b2 := Label.new(); b2.text = "高频战术刃"
	b2.add_theme_font_size_override("font_size", 15)
	b2.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	bvb.add_child(b1); bvb.add_child(b2)
	br.add_child(_card_blade)

func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.color = Color(0.03, 0.05, 0.08, 0.78)
	_ui_root.add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(710, 0)
	var sb := _make_box_style(Color(0.07, 0.10, 0.14, 0.96), Color(0.96, 0.60, 0.16), 0, 1)
	sb.border_width_top = 4
	sb.content_margin_left = 32; sb.content_margin_right = 32
	sb.content_margin_top = 26; sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var eye := Label.new()
	eye.text = "NATIVE VULKAN BUILD 05 // 射击与动态靶训练"
	eye.add_theme_font_size_override("font_size", 12)
	eye.add_theme_color_override("font_color", Color(0.96, 0.62, 0.18))
	vb.add_child(eye)

	var title := Label.new()
	title.text = "WARGAME // PARKOUR 2.0 FPS"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	vb.add_child(title)

	var desc := Label.new()
	desc.text = "动态靶 · 枪口曳光 · 分枪后坐力与开镜 · CS 灵敏度换算"
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.68, 0.76, 0.86))
	vb.add_child(desc)

	_lbl_start_keys = Label.new()
	_lbl_start_keys.add_theme_font_size_override("font_size", 13)
	_lbl_start_keys.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	vb.add_child(_lbl_start_keys)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var btn := Button.new()
	btn.text = "点击进入测试场 (锁定鼠标)"
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 46)
	btn.add_theme_font_size_override("font_size", 15)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.94, 0.56, 0.12)
	bsb.corner_radius_top_left = 3; bsb.corner_radius_top_right = 3
	bsb.corner_radius_bottom_left = 3; bsb.corner_radius_bottom_right = 3
	btn.add_theme_stylebox_override("normal", bsb)
	btn.add_theme_color_override("font_color", Color(0.05, 0.07, 0.10))
	btn.pressed.connect(func(): resume_requested.emit())
	btn_row.add_child(btn)

	var btn_kb := Button.new()
	btn_kb.text = "自定义按键 / CS灵敏度 (Tab)"
	btn_kb.custom_minimum_size = Vector2(220, 46)
	btn_kb.pressed.connect(func():
		set_start_overlay(false)
		set_tuning_open(true)
		_switch_panel_tab(true)
	)
	btn_row.add_child(btn_kb)

func _build_tuning_panel() -> void:
	_tuning_panel = PanelContainer.new()
	_tuning_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_tuning_panel.offset_left = -410
	_tuning_panel.visible = false
	var sb := _make_box_style(Color(0.06, 0.08, 0.12, 0.97), Color(0.96, 0.62, 0.18), 3, 0)
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	_tuning_panel.add_theme_stylebox_override("panel", sb)
	_ui_root.add_child(_tuning_panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	_tuning_panel.add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)
	var title := Label.new()
	title.text = "设置中心 · 实时保存"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "返回游戏 (Tab)"
	btn_close.pressed.connect(func(): resume_requested.emit())
	hdr.add_child(btn_close)

	# Dual Mode Tabs: [手感 & CS灵敏度] | [自定义按键]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root_vb.add_child(tabs)

	_btn_tab_tuning = Button.new()
	_btn_tab_tuning.text = "手感 & CS 灵敏度"
	_btn_tab_tuning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_tuning.pressed.connect(func(): _switch_panel_tab(false))
	tabs.add_child(_btn_tab_tuning)

	_btn_tab_keys = Button.new()
	_btn_tab_keys.text = "自定义按键"
	_btn_tab_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_keys.pressed.connect(func(): _switch_panel_tab(true))
	tabs.add_child(_btn_tab_keys)

	# === PAGE 1: PHYSICS & CS SENSITIVITY ===
	_page_tuning = VBoxContainer.new()
	_page_tuning.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_tuning.add_theme_constant_override("separation", 8)
	root_vb.add_child(_page_tuning)

	_lbl_cs_info = Label.new()
	_lbl_cs_info.add_theme_font_size_override("font_size", 12)
	_lbl_cs_info.add_theme_color_override("font_color", Color(0.24, 0.84, 1.0))
	_page_tuning.add_child(_lbl_cs_info)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	_page_tuning.add_child(prow)
	for pair in [["warframe", "星际战甲原味"], ["hyper", "极致高速流"], ["floaty", "滞空滑翔流"]]:
		var pb := Button.new()
		pb.text = pair[1]
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = pair[0]
		pb.pressed.connect(func():
			config.apply_preset(key)
			_sync_tuning_ui()
			settings_changed.emit()
		)
		prow.add_child(pb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_tuning.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var cur_group := ""
	for spec in ParkourConfig.SLIDERS:
		if spec["group"] != cur_group:
			cur_group = spec["group"]
			var gl := Label.new()
			gl.text = "\n" + cur_group
			gl.add_theme_font_size_override("font_size", 12)
			gl.add_theme_color_override("font_color", Color(0.24, 0.80, 1.0))
			list.add_child(gl)

		var k: String = spec["key"]
		if spec.get("bool", false):
			var cb := CheckBox.new()
			cb.text = spec["label"]
			cb.button_pressed = bool(config.get(k))
			cb.toggled.connect(func(v: bool):
				config.set(k, v)
				settings_changed.emit()
			)
			list.add_child(cb)
			_tuning_controls[k] = {"ctrl": cb, "bool": true}
		else:
			var row_hb := HBoxContainer.new()
			var nl := Label.new()
			nl.text = spec["label"]
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.add_theme_font_size_override("font_size", 12)
			var vl := Label.new()
			vl.add_theme_font_size_override("font_size", 12)
			vl.add_theme_color_override("font_color", Color(0.98, 0.64, 0.18))
			row_hb.add_child(nl)
			row_hb.add_child(vl)
			list.add_child(row_hb)

			var sl := HSlider.new()
			sl.min_value = spec["min"]
			sl.max_value = spec["max"]
			sl.step = spec["step"]
			sl.value = float(config.get(k))
			var unit: String = spec["unit"]
			var step_val: float = spec["step"]
			var fmt := "%.2f" if step_val < 0.1 else ("%.1f" if step_val < 1.0 else "%.0f")
			vl.text = (fmt % sl.value) + (" " + unit if unit != "" else "")
			sl.value_changed.connect(func(v: float):
				config.set(k, v)
				vl.text = (fmt % v) + (" " + unit if unit != "" else "")
				_update_cs_info_label()
				settings_changed.emit()
			)
			list.add_child(sl)
			_tuning_controls[k] = {"ctrl": sl, "val_lbl": vl, "fmt": fmt, "unit": unit, "bool": false}

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_page_tuning.add_child(foot)

	var b_pos := Button.new()
	b_pos.text = "重置位置"
	b_pos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_pos.pressed.connect(func(): reset_pos_requested.emit())
	foot.add_child(b_pos)

	var b_def := Button.new()
	b_def.text = "恢复默认参数"
	b_def.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_def.pressed.connect(func():
		config.reset_defaults()
		_sync_tuning_ui()
		settings_changed.emit()
	)
	foot.add_child(b_def)

	# === PAGE 2: INTERACTIVE CUSTOM KEYBINDS ===
	_page_keybinds = VBoxContainer.new()
	_page_keybinds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_keybinds.add_theme_constant_override("separation", 8)
	_page_keybinds.visible = false
	root_vb.add_child(_page_keybinds)

	var kb_tip := Label.new()
	kb_tip.text = "点击右侧按键后，按下任意键盘键或鼠标键（含侧键4/5）即可绑定，按 Esc 取消。"
	kb_tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	kb_tip.add_theme_font_size_override("font_size", 12)
	kb_tip.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88))
	_page_keybinds.add_child(kb_tip)

	var kb_scroll := ScrollContainer.new()
	kb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_keybinds.add_child(kb_scroll)

	var kb_list := VBoxContainer.new()
	kb_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb_list.add_theme_constant_override("separation", 6)
	kb_scroll.add_child(kb_list)

	for def in KeybindManager.ACTION_DEFS:
		var aid: String = def["id"]
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = def["label"]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(118, 28)
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func():
			awaiting_rebind_action = aid
			_sync_rebind_buttons()
		)
		row.add_child(btn)
		kb_list.add_child(row)
		_rebind_buttons[aid] = btn

	var b_kb_reset := Button.new()
	b_kb_reset.text = "恢复默认键位 (Alt滑铲 / Ctrl翻滚)"
	b_kb_reset.pressed.connect(func():
		awaiting_rebind_action = ""
		keybinds.reset_defaults()
		_sync_rebind_buttons()
		refresh_keybind_texts()
		settings_changed.emit()
	)
	_page_keybinds.add_child(b_kb_reset)

	_switch_panel_tab(false)

func _switch_panel_tab(show_keys: bool) -> void:
	awaiting_rebind_action = ""
	_page_tuning.visible = not show_keys
	_page_keybinds.visible = show_keys
	_btn_tab_tuning.modulate = Color(1, 1, 1) if not show_keys else Color(0.6, 0.66, 0.72)
	_btn_tab_keys.modulate = Color(1, 1, 1) if show_keys else Color(0.6, 0.66, 0.72)
	if show_keys:
		_sync_rebind_buttons()
	else:
		_sync_tuning_ui()

func _sync_rebind_buttons() -> void:
	for aid in _rebind_buttons.keys():
		var btn: Button = _rebind_buttons[aid]
		if awaiting_rebind_action == aid:
			btn.text = "[ 请按键… ]"
			btn.modulate = Color(1.0, 0.68, 0.20)
		else:
			btn.text = keybinds.get_binding_label(aid)
			btn.modulate = Color(0.92, 0.96, 1.0)

func _update_cs_info_label() -> void:
	var cm360 := config.get_cm_per_360(800.0)
	var hfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(config.base_fov * 0.5)) * (16.0 / 9.0)))
	_lbl_cs_info.text = "CS 换算参考: 800 DPI ≈ %.1f cm/360°  |  16:9 水平 FOV ≈ %.1f°" % [cm360, hfov]

func _sync_tuning_ui() -> void:
	_update_cs_info_label()
	for k in _tuning_controls.keys():
		var item: Dictionary = _tuning_controls[k]
		if item["bool"]:
			(item["ctrl"] as CheckBox).button_pressed = bool(config.get(k))
		else:
			var v := float(config.get(k))
			(item["ctrl"] as HSlider).set_value_no_signal(v)
			var u: String = item["unit"]
			(item["val_lbl"] as Label).text = (item["fmt"] % v) + (" " + u if u != "" else "")

func update_hud(zone_name: String, dt: float) -> void:
	_lbl_zone.text = zone_name
	_lbl_fps.text = "%d FPS · 120HZ PHYS · CS SENS %.2f" % [Engine.get_frames_per_second(), config.cs_sensitivity]

	var spd := player.velocity.length()
	_lbl_speed.text = "%.1f m/s" % spd
	var pct := clampf(spd / 27.0, 0.0, 1.0)
	_speed_bar.size.x = 240.0 * pct
	_speed_bar.color = Color(0.98, 0.62, 0.16) if spd > 18.5 else (Color(0.22, 0.80, 1.0) if spd > 11.0 else Color(0.84, 0.88, 0.94))

	var info: Array = STATE_INFO.get(player.locomotion, [player.locomotion, Color.WHITE])
	var st_text: String = info[0]
	var st_col: Color = info[1]
	if player.combat != "NONE":
		var cmap := {
			"MELEE_1": "MELEE COMBO 1 // 斩击",
			"MELEE_2": "MELEE COMBO 2 // 反手斩",
			"MELEE_3": "MELEE COMBO 3 // 重劈",
			"MELEE_SPIN": "SLIDE SPIN // 滑铲旋风斩",
			"MELEE_AIR": "AIR SLASH // 空中突刺斩",
			"MELEE_SLAM_DIVE": "GROUND SLAM // 空中下砸",
			"MELEE_SLAM_RECOVERY": "SLAM IMPACT (可滑铲/翻滚打断)",
		}
		st_text = cmap.get(player.combat, player.combat)
		st_col = Color(0.98, 0.62, 0.16)
	elif player.reload_timer > 0.0:
		st_text = "RELOADING… (随时可打断)"
		st_col = Color(0.98, 0.78, 0.24)

	_lbl_state.text = st_text
	_lbl_state.add_theme_color_override("font_color", st_col)

	var sprint_txt := "自动冲刺" if config.auto_sprint else ("按住 " + keybinds.get_binding_label("sprint") + " 冲刺")
	_lbl_sub.text = "ALT %.1fm   |   COMBO %d   |   %s" % [maxf(0.0, player.global_position.y), player.melee_combo_count, sprint_txt]

	# Weapon & Ammo readout
	if player.selected_gun == "shotgun":
		_lbl_gun_name.text = "2 // M870 战术霰弹"
	elif player.selected_gun == "smg":
		_lbl_gun_name.text = "3 // CAR-9 冲锋枪"
	else:
		_lbl_gun_name.text = "1 // MK-18 突击卡宾"

	if player.reload_timer > 0.0:
		_lbl_ammo.text = "换弹中 %.1fs" % player.reload_timer
		_lbl_ammo.add_theme_color_override("font_color", Color(0.98, 0.75, 0.20))
	else:
		_lbl_ammo.text = "%d / ∞" % player.get_current_ammo()
		_lbl_ammo.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0) if player.get_current_ammo() > 3 else Color(0.98, 0.34, 0.28))

	_card_rifle.modulate.a = 1.0 if player.active_weapon == "rifle" else 0.42
	_card_blade.modulate.a = 1.0 if player.active_weapon == "blade" else 0.42

	for i in _cancel_slots.size():
		if _cancel_life[i] > 0.0:
			_cancel_life[i] -= dt
			_cancel_slots[i].visible = _cancel_life[i] > 0.0
			_cancel_slots[i].modulate.a = clampf(_cancel_life[i] / 0.35, 0.0, 1.0)
	_hit_age += dt
	_kill_time = maxf(0.0, _kill_time - dt)
	_hitmarker_timer -= dt

	for s in _speed_seeds:
		s["offset"] = fmod(float(s["offset"]) + dt * float(s["speed"]) * (0.8 + player.speed_lines_intensity), 1.0)

	_canvas_draw.queue_redraw()

func _on_hud_draw() -> void:
	if player == null:
		return
	var sz := _canvas_draw.size
	var c := sz * 0.5

	# 1. Peripheral kinetic speed lines
	var intensity := player.speed_lines_intensity
	if intensity > 0.03:
		var max_r := c.length()
		var is_bj := player.locomotion == "BULLET_JUMP"
		for s in _speed_seeds:
			var ang: float = s["angle"]
			var off: float = s["offset"]
			var r0 := max_r * (0.50 + off * 0.34)
			var r1 := r0 + max_r * float(s["len"]) * (0.5 + intensity * 0.7)
			var dir := Vector2(cos(ang), sin(ang))
			var a := intensity * (1.0 - off) * (0.52 if is_bj else 0.28)
			var col := Color(0.22, 0.80, 1.0, a) if is_bj else Color(0.90, 0.94, 0.98, a)
			_canvas_draw.draw_line(c + dir * r0, c + dir * r1, col, 2.2 if is_bj else 1.4, true)

	# 2. Dynamic Crosshair (fades cleanly when looking through 3D holographic sight in ADS!)
	var spd := player.velocity.length()
	var ch_alpha := 0.94 * (1.0 - smoothstep(0.4, 0.94, player.ads_blend)) if player.active_weapon == "rifle" else 0.92
	var pulse := 6.0 * exp(-18.0 * _hit_age) * cos(_hit_age * 34.0)
	var ch_col := Color(0.96, 0.98, 1.0, ch_alpha)
	if player.active_weapon == "rifle" and player.selected_gun == "shotgun":
		var r := 22.0 + pulse + minf(14.0, spd * 0.45) + player.recoil_kick * 15.0 - player.ads_blend * 10.0
		_canvas_draw.draw_circle(c, 1.8, ch_col)
		_canvas_draw.draw_arc(c, r, 0, TAU, 32, Color(0.96, 0.98, 1.0, ch_alpha * 0.7), 1.8, true)
	else:
		var spread := 6.5 + pulse + minf(15.0, spd * 0.45) + player.recoil_kick * 14.0 - player.ads_blend * 5.0
		_canvas_draw.draw_circle(c, 1.6, ch_col)
		if ch_alpha > 0.22:
			_canvas_draw.draw_line(c + Vector2(0, -spread), c + Vector2(0, -spread - 7), ch_col, 2.0)
			_canvas_draw.draw_line(c + Vector2(0, spread), c + Vector2(0, spread + 7), ch_col, 2.0)
			_canvas_draw.draw_line(c + Vector2(-spread, 0), c + Vector2(-spread - 7, 0), ch_col, 2.0)
			_canvas_draw.draw_line(c + Vector2(spread, 0), c + Vector2(spread + 7, 0), ch_col, 2.0)

	# 3. COD / CS Hitmarker (white hit, gold headshot crit, red kill!)
	if _hitmarker_timer > 0.0:
		var hcol := Color(0.98, 0.24, 0.24, 0.95) if _hitmarker_kill else (Color(1.0, 0.78, 0.16, 0.98) if _hitmarker_headshot else Color(1, 1, 1, 0.95))
		var w := 2.6 if (_hitmarker_kill or _hitmarker_headshot) else 1.8
		var len_o := 14.0 if _hitmarker_headshot else 12.0
		hcol.a *= smoothstep(0.0, 0.07, _hitmarker_timer)
		for diag in DIAGONALS:
			_canvas_draw.draw_line(c + diag * (5.0 + pulse), c + diag * (len_o + pulse), hcol, w, true)
	if _kill_time > 0.0:
		var caption := "爆头击杀" if _kill_head else "击杀确认"
		var tint := Color(1.0, 0.79, 0.24) if _kill_head else Color(1.0, 0.38, 0.26)
		tint.a = smoothstep(0.0, 0.19, _kill_time)
		var at := c + Vector2(-60, -49.0 - 12.0 * (0.58 - _kill_time))
		_canvas_draw.draw_string_outline(_ui_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, 4, Color(0.03, 0.05, 0.09, tint.a))
		_canvas_draw.draw_string(_ui_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, tint)

	# 4. Wall Proximity Indicators
	if not player.is_on_floor() and player.wall_probe_hit:
		var wc := Color(0.98, 0.62, 0.16, 0.92)
		if player.wall_probe_side == "left":
			_canvas_draw.draw_arc(c, 54.0, PI * 0.78, PI * 1.22, 16, wc, 3.2, true)
		elif player.wall_probe_side == "right":
			_canvas_draw.draw_arc(c, 54.0, -PI * 0.22, PI * 0.22, 16, wc, 3.2, true)
		elif player.wall_probe_side == "front":
			_canvas_draw.draw_arc(c, 54.0, -PI * 0.72, -PI * 0.28, 16, wc, 3.2, true)

	# 5. Aim Glide / Wall Latch / Reload Ring
	if player.reload_timer > 0.0:
		var prog := 1.0 - (player.reload_timer / maxf(0.01, player.reload_duration))
		_canvas_draw.draw_arc(c, 34.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 32, Color(0.98, 0.76, 0.20, 0.9), 2.8, true)
	else:
		var show_arc := player.locomotion == "AIM_GLIDE" or player.locomotion == "WALL_LATCH" or player.aim_glide_energy < 0.98 or player.wall_latch_energy < 0.98
		if show_arc:
			var e := player.wall_latch_energy if player.locomotion == "WALL_LATCH" else player.aim_glide_energy
			var col := Color(0.98, 0.62, 0.16, 0.92) if player.locomotion == "WALL_LATCH" else Color(0.22, 0.80, 1.0, 0.92)
			_canvas_draw.draw_arc(c, 42.0, -PI * 0.5, -PI * 0.5 + TAU, 36, Color(1, 1, 1, 0.12), 2.5, true)
			if e > 0.01:
				_canvas_draw.draw_arc(c, 42.0, -PI * 0.5, -PI * 0.5 + TAU * e, 36, col, 3.0, true)

	# 6. Diegetic Air Resource Pips right below crosshair
	var font := _ui_font if _ui_font else ThemeDB.fallback_font
	var pip_y := c.y + 60.0
	var pips := [
		["◆ BJ", player.bullet_jump_available, Color(0.22, 0.80, 1.0), -54.0],
		["▲ 2J", player.double_jump_available, Color(0.22, 0.80, 1.0), 0.0],
		["» ROLL", player.roll_cooldown <= 0.0, Color(0.98, 0.62, 0.16), 58.0],
	]
	for p in pips:
		var ready: bool = p[1]
		var col: Color = p[2]
		var px := c.x + float(p[3])
		var rect := Rect2(px - 24.0, pip_y - 10.0, 48.0, 20.0)
		_canvas_draw.draw_rect(rect, Color(col.r, col.g, col.b, 0.22) if ready else Color(0.08, 0.10, 0.14, 0.55), true)
		_canvas_draw.draw_rect(rect, Color(col.r, col.g, col.b, 0.85) if ready else Color(0.4, 0.46, 0.54, 0.35), false, 1.2)
		_canvas_draw.draw_string(font, Vector2(px - 18.0, pip_y + 4.0), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col if ready else Color(0.55, 0.60, 0.68, 0.5))
