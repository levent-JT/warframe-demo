class_name TuningPanel
extends PanelContainer

# Unified 4-Tab Configuration Center ("配置"):
#   Tab 0: 画面 (Graphics Quality Preset, Vertical FOV 65-120, Delta Force 1x Optics)
#   Tab 1: 灵敏度 (CS2 Mouse Sensitivity, ADS Zoom Ratio, Auto-Sprint, Mobility readout)
#   Tab 2: 声音 (Master Volume, SFX Volume, Mute Toggle, Audio Test)
#   Tab 3: 按键 (Full Keyboard & Mouse/Side-Button Rebind + Clear to Unbound + Conflict Swap)

signal close_requested()
signal settings_changed()
signal graphics_changed(level: int)
signal audio_changed()
signal audio_test_requested()
signal keybinds_changed()
signal optic_1x_changed(optic_id: String)

const Quality = preload("res://scripts/core/graphics_quality.gd")
const WeaponSkins = preload("res://scripts/weapons/definitions/weapon_skins.gd")
const BIND_TIP := "点击按钮后按键或鼠标键（含侧键 4/5）。按 Delete 或点 [×] 清空，Esc 取消。"

var config: ParkourConfig
var keybinds: KeybindManager
var awaiting_rebind_action: String = ""

var _pages: Array[Control] = []
var _tab_btns: Array[Button] = []
var _active_tab: int = 0

# Graphics controls
var _quality_btns: Array[Button] = []
var _optic_buttons: Dictionary = {}
var _fov_slider: HSlider
var _fov_val_lbl: Label

# Sensitivity controls
var _lbl_cs_info: Label
var _sens_controls: Dictionary = {}

# Audio controls
var _chk_mute: CheckBox
var _sl_master: HSlider
var _lbl_master: Label
var _sl_sfx: HSlider
var _lbl_sfx: Label

# Keybind controls
var _bind_tip: Label
var _rebind_buttons: Dictionary = {}

func setup(cfg: ParkourConfig, kb: KeybindManager) -> void:
	config = cfg
	keybinds = kb

	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	offset_left = -460
	visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = HudStyles.GLASS_BG_SOLID
	sb.border_color = HudStyles.ACCENT_CRIMSON
	sb.border_width_left = 3
	sb.content_margin_left = 20
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 14
	add_theme_stylebox_override("panel", sb)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_vb.add_child(hdr)

	var title := HudStyles.make_label("配置中心 · 自动保存", 16, HudStyles.TEXT_PRIMARY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "返回 (Tab)"
	btn_close.add_theme_font_size_override("font_size", 13)
	HudStyles.style_button(btn_close, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	btn_close.pressed.connect(func(): close_requested.emit())
	hdr.add_child(btn_close)

	# 4 Unified Category Tabs: 画面 | 灵敏度 | 声音 | 按键
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root_vb.add_child(tabs)
	var tab_names := ["画面", "灵敏度", "声音", "按键"]
	for i: int in tab_names.size():
		var tb := Button.new()
		tb.text = tab_names[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 32)
		tb.add_theme_font_size_override("font_size", 13)
		tb.pressed.connect(switch_tab_index.bind(i))
		tabs.add_child(tb)
		_tab_btns.append(tb)

	_pages = [
		_build_graphics_page(root_vb),
		_build_sensitivity_page(root_vb),
		_build_audio_page(root_vb),
		_build_keybinds_page(root_vb),
	]
	switch_tab_index(0)

func _build_graphics_page(root_vb: VBoxContainer) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	root_vb.add_child(page)

	# Quality Presets
	page.add_child(HudStyles.make_label("画质预设 (Forward+ Vulkan)", 12, HudStyles.ACCENT_CYAN))
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	page.add_child(q_row)
	for i: int in Quality.PRESET_NAMES.size():
		var qb := Button.new()
		qb.text = String(Quality.PRESET_NAMES[i])
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 36)
		qb.add_theme_font_size_override("font_size", 13)
		qb.pressed.connect(func():
			if config.graphics_level == i:
				return
			config.graphics_level = i
			_sync_graphics_ui()
			graphics_changed.emit(i)
			settings_changed.emit()
		)
		q_row.add_child(qb)
		_quality_btns.append(qb)

	var q_hint := HudStyles.make_label("性能: 100% 渲染 + FXAA + 2K 阴影  |  满配: 133% 超采样 + 4×MSAA + 8K 阴影 + SSAO/SSIL", 11, HudStyles.TEXT_MUTED)
	q_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(q_hint)

	# Vertical FOV Slider (65 - 120)
	page.add_child(HudStyles.make_label("\n视野范围 (FOV)", 12, HudStyles.ACCENT_CYAN))
	var fov_row := HBoxContainer.new()
	var fov_nl := HudStyles.make_label("垂直视野 (65°–120°)", 12, HudStyles.TEXT_SOFT)
	fov_nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fov_val_lbl = HudStyles.make_label("", 12, HudStyles.ACCENT_GOLD)
	fov_row.add_child(fov_nl)
	fov_row.add_child(_fov_val_lbl)
	page.add_child(fov_row)

	_fov_slider = HSlider.new()
	_fov_slider.min_value = 65.0
	_fov_slider.max_value = 120.0
	_fov_slider.step = 1.0
	_fov_slider.value = config.base_fov
	_fov_slider.value_changed.connect(func(v: float):
		if config.base_fov == v:
			return
		config.base_fov = v
		_sync_graphics_ui()
		_update_cs_info_label()
		settings_changed.emit()
	)
	page.add_child(_fov_slider)

	# Delta Force 1x Optics Selector
	page.add_child(HudStyles.make_label("\n步枪 / 微冲一倍镜（三角洲热门）", 12, HudStyles.ACCENT_CYAN))
	var optic_grid := GridContainer.new()
	optic_grid.columns = 2
	optic_grid.add_theme_constant_override("h_separation", 6)
	optic_grid.add_theme_constant_override("v_separation", 6)
	page.add_child(optic_grid)
	for oid: String in WeaponSkins.OPTICS_1X:
		var ob := Button.new()
		ob.text = String(WeaponSkins.OPTIC_1X_NAMES[oid])
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 32)
		ob.add_theme_font_size_override("font_size", 12)
		ob.pressed.connect(func():
			if config.optic_1x == oid:
				return
			config.optic_1x = oid
			_sync_graphics_ui()
			optic_1x_changed.emit(oid)
			settings_changed.emit()
		)
		optic_grid.add_child(ob)
		_optic_buttons[oid] = ob

	return page

func _build_sensitivity_page(root_vb: VBoxContainer) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	root_vb.add_child(page)

	var cs_pill := PanelContainer.new()
	cs_pill.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 6, 10, 6))
	_lbl_cs_info = HudStyles.make_label("", 11, HudStyles.ACCENT_CYAN)
	cs_pill.add_child(_lbl_cs_info)
	page.add_child(cs_pill)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var sens_specs := [
		{"key": "cs_sensitivity", "label": "CS2 鼠标灵敏度 (m_yaw=0.022°)", "group": "鼠标瞄准", "min": 0.1, "max": 6.0, "step": 0.01, "unit": ""},
		{"key": "cs_zoom_ratio", "label": "开镜灵敏度倍率", "group": "鼠标瞄准", "min": 0.4, "max": 1.5, "step": 0.02, "unit": "×"},
		{"key": "auto_sprint", "label": "自动冲刺 (V 键亦可切换)", "group": "移动手感", "bool": true},
		{"key": "mobility", "label": "当前出战机动性 (亦可于「配装」按方案保存)", "group": "移动手感", "min": 0.7, "max": 1.3, "step": 0.1, "unit": "×"},
	]

	var cur_group := ""
	for spec: Dictionary in sens_specs:
		var grp: String = str(spec["group"])
		if grp != cur_group:
			cur_group = grp
			list.add_child(HudStyles.make_label("\n" + cur_group, 12, HudStyles.ACCENT_CYAN))
		var k: String = str(spec["key"])
		if bool(spec.get("bool", false)):
			var cb := CheckBox.new()
			cb.text = str(spec["label"])
			cb.add_theme_font_size_override("font_size", 12)
			cb.add_theme_color_override("font_color", HudStyles.TEXT_SOFT)
			cb.button_pressed = bool(config.get(k))
			cb.toggled.connect(func(v: bool):
				config.set(k, v)
				settings_changed.emit()
			)
			list.add_child(cb)
			_sens_controls[k] = {"ctrl": cb, "bool": true}
		else:
			var row_hb := HBoxContainer.new()
			var nl := HudStyles.make_label(str(spec["label"]), 12, HudStyles.TEXT_SOFT)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var vl := HudStyles.make_label("", 12, HudStyles.ACCENT_GOLD)
			row_hb.add_child(nl)
			row_hb.add_child(vl)
			list.add_child(row_hb)

			var sl := HSlider.new()
			sl.min_value = float(spec["min"])
			sl.max_value = float(spec["max"])
			sl.step = float(spec["step"])
			sl.value = float(config.get(k))
			var unit: String = str(spec["unit"])
			var step_val: float = float(spec["step"])
			var fmt: String = "%.2f" if step_val < 0.1 else ("%.1f" if step_val < 1.0 else "%.0f")
			sl.value_changed.connect(func(v: float):
				if float(config.get(k)) == v:
					return
				config.set(k, v)
				vl.text = (fmt % float(config.get(k))) + (" " + unit if unit != "" else "")
				_update_cs_info_label()
				settings_changed.emit()
			)
			list.add_child(sl)
			_sens_controls[k] = {"ctrl": sl, "val_lbl": vl, "fmt": fmt, "unit": unit, "bool": false}

	var b_def := Button.new()
	b_def.text = "恢复默认灵敏度与画面/声音参数"
	b_def.add_theme_font_size_override("font_size", 12)
	HudStyles.style_button(b_def, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	b_def.pressed.connect(func():
		config.reset_defaults()
		sync_tuning_ui()
		audio_changed.emit()
		settings_changed.emit()
	)
	page.add_child(b_def)
	return page

func _build_audio_page(root_vb: VBoxContainer) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	root_vb.add_child(page)

	page.add_child(HudStyles.make_label("音频混音控制", 12, HudStyles.ACCENT_CYAN))

	_chk_mute = CheckBox.new()
	_chk_mute.text = "全部静音"
	_chk_mute.add_theme_font_size_override("font_size", 13)
	_chk_mute.add_theme_color_override("font_color", HudStyles.TEXT_PRIMARY)
	_chk_mute.toggled.connect(func(v: bool):
		config.muted = v
		audio_changed.emit()
		settings_changed.emit()
	)
	page.add_child(_chk_mute)

	# Master Volume
	var m_row := HBoxContainer.new()
	var m_lbl := HudStyles.make_label("主音量", 12, HudStyles.TEXT_SOFT)
	m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_master = HudStyles.make_label("100%", 12, HudStyles.ACCENT_GOLD)
	m_row.add_child(m_lbl)
	m_row.add_child(_lbl_master)
	page.add_child(m_row)

	_sl_master = HSlider.new()
	_sl_master.min_value = 0.0
	_sl_master.max_value = 1.0
	_sl_master.step = 0.05
	_sl_master.value_changed.connect(func(v: float):
		config.master_volume = v
		_lbl_master.text = "%d%%" % roundi(config.master_volume * 100.0)
		audio_changed.emit()
		settings_changed.emit()
	)
	page.add_child(_sl_master)

	# SFX Volume
	var s_row := HBoxContainer.new()
	var s_lbl := HudStyles.make_label("战斗与跑酷音效音量", 12, HudStyles.TEXT_SOFT)
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_sfx = HudStyles.make_label("100%", 12, HudStyles.ACCENT_GOLD)
	s_row.add_child(s_lbl)
	s_row.add_child(_lbl_sfx)
	page.add_child(s_row)

	_sl_sfx = HSlider.new()
	_sl_sfx.min_value = 0.0
	_sl_sfx.max_value = 1.0
	_sl_sfx.step = 0.05
	_sl_sfx.value_changed.connect(func(v: float):
		config.sfx_volume = v
		_lbl_sfx.text = "%d%%" % roundi(config.sfx_volume * 100.0)
		audio_changed.emit()
		settings_changed.emit()
	)
	page.add_child(_sl_sfx)

	var btn_test := Button.new()
	btn_test.text = "试听当前音效音量"
	btn_test.custom_minimum_size = Vector2(0, 34)
	btn_test.add_theme_font_size_override("font_size", 13)
	HudStyles.style_button(btn_test, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	btn_test.pressed.connect(func(): audio_test_requested.emit())
	page.add_child(btn_test)

	return page

func _build_keybinds_page(root_vb: VBoxContainer) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	root_vb.add_child(page)

	_bind_tip = HudStyles.make_label(BIND_TIP, 11, HudStyles.TEXT_SOFT)
	_bind_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_bind_tip)

	var kb_scroll := ScrollContainer.new()
	kb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(kb_scroll)

	var kb_list := VBoxContainer.new()
	kb_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kb_list.add_theme_constant_override("separation", 6)
	kb_scroll.add_child(kb_list)

	for def: Dictionary in KeybindManager.ACTION_DEFS:
		var aid: String = str(def["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := HudStyles.make_label(str(def["label"]), 12, HudStyles.TEXT_SOFT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 28)
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func():
			awaiting_rebind_action = aid
			_bind_tip.text = "请按新按键或鼠标键；按 Delete 清空为空，Esc 取消。"
			sync_rebind_buttons()
		)
		row.add_child(btn)

		var clr := Button.new()
		clr.text = "×"
		clr.tooltip_text = "清空按键（不绑定）"
		clr.custom_minimum_size = Vector2(28, 28)
		clr.add_theme_font_size_override("font_size", 12)
		HudStyles.style_button(clr, HudStyles.BTN_GLASS_BG, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_MUTED, 5, HudStyles.GLASS_BORDER)
		clr.pressed.connect(func():
			if awaiting_rebind_action == aid:
				awaiting_rebind_action = ""
			keybinds.clear_binding(aid)
			_bind_tip.text = "已清空  %s（未绑定）" % str(def["label"])
			sync_rebind_buttons()
			keybinds_changed.emit()
			settings_changed.emit()
		)
		row.add_child(clr)

		kb_list.add_child(row)
		_rebind_buttons[aid] = btn

	var b_kb_reset := Button.new()
	b_kb_reset.text = "恢复默认键位 (Alt 滑铲 / Ctrl 翻滚)"
	b_kb_reset.add_theme_font_size_override("font_size", 12)
	HudStyles.style_button(b_kb_reset, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	b_kb_reset.pressed.connect(func():
		awaiting_rebind_action = ""
		keybinds.reset_defaults()
		_bind_tip.text = BIND_TIP
		sync_rebind_buttons()
		keybinds_changed.emit()
		settings_changed.emit()
	)
	page.add_child(b_kb_reset)
	return page

func set_open(open: bool) -> void:
	awaiting_rebind_action = ""
	visible = open
	if open:
		sync_tuning_ui()
		sync_rebind_buttons()

func switch_tab_index(idx: int) -> void:
	awaiting_rebind_action = ""
	_active_tab = clampi(idx, 0, _pages.size() - 1)
	for i: int in _pages.size():
		_pages[i].visible = (i == _active_tab)
		if i == _active_tab:
			HudStyles.style_button(_tab_btns[i], HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 6)
		else:
			HudStyles.style_button(_tab_btns[i], HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_MUTED, 6, HudStyles.GLASS_BORDER)
	if _active_tab == 3:
		sync_rebind_buttons()
	else:
		sync_tuning_ui()

func switch_tab(show_keys: bool) -> void:
	switch_tab_index(3 if show_keys else 0)

func try_capture_rebind(event: InputEvent) -> bool:
	if awaiting_rebind_action == "":
		return false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return true
		if ke.physical_keycode == KEY_ESCAPE:
			_bind_tip.text = BIND_TIP
			awaiting_rebind_action = ""
			sync_rebind_buttons()
			return true
		if ke.physical_keycode == KEY_DELETE:
			var action := awaiting_rebind_action
			keybinds.clear_binding(action)
			awaiting_rebind_action = ""
			sync_rebind_buttons()
			_bind_tip.text = "已清空  %s（未绑定）" % _binding_description(action)
			keybinds_changed.emit()
			settings_changed.emit()
			return true
		_capture_binding("key", ke.physical_keycode)
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return true
		_capture_binding("mouse", mb.button_index)
		return true
	return false

func _capture_binding(kind: String, code: int) -> void:
	if not KeybindManager.valid_binding(kind, code):
		_bind_tip.text = "该按键不可绑定，请换一个键，或按 Esc 取消。"
		return
	var action := awaiting_rebind_action
	var other := keybinds.swap_binding(action, kind, code)
	awaiting_rebind_action = ""
	sync_rebind_buttons()
	_bind_tip.text = "已绑定  " + _binding_description(action)
	if not other.is_empty():
		_bind_tip.text = "已互换  %s  ↔  %s" % [_binding_description(action), _binding_description(other)]
	keybinds_changed.emit()
	settings_changed.emit()

func _binding_description(action: String) -> String:
	for definition: Dictionary in KeybindManager.ACTION_DEFS:
		if definition.id == action:
			return "%s [%s]" % [definition.label, keybinds.get_binding_label(action)]
	return action

func sync_rebind_buttons() -> void:
	for aid: String in _rebind_buttons.keys():
		var btn: Button = _rebind_buttons[aid] as Button
		if awaiting_rebind_action == aid:
			btn.text = "[ 请按键… ]"
			HudStyles.style_button(btn, HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 5)
		else:
			btn.text = keybinds.get_binding_label(aid)
			var empty := keybinds.is_unbound(aid)
			var text_col := HudStyles.TEXT_MUTED if empty else HudStyles.TEXT_PRIMARY
			HudStyles.style_button(btn, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, text_col, 5, HudStyles.GLASS_BORDER)

func _sync_graphics_ui() -> void:
	for i: int in _quality_btns.size():
		var sel := config.graphics_level == i
		if sel:
			HudStyles.style_button(_quality_btns[i], HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 5)
		else:
			HudStyles.style_button(_quality_btns[i], HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_SOFT, 5, HudStyles.GLASS_BORDER)
	_fov_slider.set_value_no_signal(config.base_fov)
	var hfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(config.base_fov * 0.5)) * (16.0 / 9.0)))
	_fov_val_lbl.text = "%.0f°  (16:9 HFOV %.0f°)" % [config.base_fov, hfov]
	for oid: String in _optic_buttons.keys():
		var ob: Button = _optic_buttons[oid] as Button
		var selected := config.optic_1x == oid
		if selected:
			HudStyles.style_button(ob, HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 5)
		else:
			HudStyles.style_button(ob, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_SOFT, 5, HudStyles.GLASS_BORDER)

func _sync_audio_ui() -> void:
	_chk_mute.set_pressed_no_signal(config.muted)
	_sl_master.set_value_no_signal(config.master_volume)
	_lbl_master.text = "%d%%" % roundi(config.master_volume * 100.0)
	_sl_sfx.set_value_no_signal(config.sfx_volume)
	_lbl_sfx.text = "%d%%" % roundi(config.sfx_volume * 100.0)

func _update_cs_info_label() -> void:
	var cm360: float = config.get_cm_per_360(800.0)
	var hfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(config.base_fov * 0.5)) * (16.0 / 9.0)))
	var max_hp := int(roundf(config.get_max_health()))
	_lbl_cs_info.text = "800 DPI %.1f cm/360° · HFOV %.0f°\n当前机动 %.1f× → 生命 %d + 护盾 100 (总 %d)" % [cm360, hfov, config.mobility, max_hp, max_hp + 100]

func sync_tuning_ui() -> void:
	_sync_graphics_ui()
	_sync_audio_ui()
	_update_cs_info_label()
	for k: String in _sens_controls.keys():
		var item: Dictionary = _sens_controls[k] as Dictionary
		if bool(item["bool"]):
			(item["ctrl"] as CheckBox).set_pressed_no_signal(bool(config.get(k)))
		else:
			var v: float = float(config.get(k))
			(item["ctrl"] as HSlider).set_value_no_signal(v)
			var u: String = str(item["unit"])
			var fmt: String = str(item["fmt"])
			(item["val_lbl"] as Label).text = (fmt % v) + (" " + u if u != "" else "")
