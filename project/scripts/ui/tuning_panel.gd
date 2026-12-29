class_name TuningPanel
extends PanelContainer

signal resume_requested()
signal settings_changed()
signal keybinds_changed()
signal optic_1x_changed(optic_id: String)

const WeaponSkins = preload("res://scripts/weapons/definitions/weapon_skins.gd")

var config: ParkourConfig
var keybinds: KeybindManager
var awaiting_rebind_action: String = ""

var _page_tuning: VBoxContainer
var _page_keybinds: VBoxContainer
var _btn_tab_tuning: Button
var _btn_tab_keys: Button
var _lbl_cs_info: Label
var _tuning_controls: Dictionary = {}
var _optic_buttons: Dictionary = {}
const BIND_TIP := "点击按钮后按键或鼠标键（含侧键 4/5）。按 Delete 或点 [×] 清空，Esc 取消。"
var _bind_tip: Label
var _rebind_buttons: Dictionary = {}

func setup(cfg: ParkourConfig, kb: KeybindManager) -> void:
	config = cfg
	keybinds = kb

	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	offset_left = -410
	visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = HudStyles.GLASS_BG_SOLID
	sb.border_color = HudStyles.ACCENT_CRIMSON
	sb.border_width_left = 3
	sb.content_margin_left = 20
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	sb.shadow_size = 14
	add_theme_stylebox_override("panel", sb)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_vb.add_child(hdr)

	var title := HudStyles.make_label("设置中心 · 自动保存", 15, HudStyles.TEXT_PRIMARY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "返回 (Tab)"
	btn_close.add_theme_font_size_override("font_size", 14)
	HudStyles.style_button(btn_close, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	btn_close.pressed.connect(func(): resume_requested.emit())
	hdr.add_child(btn_close)

	# Dual Mode Tabs: [手感 & CS灵敏度] | [自定义按键]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root_vb.add_child(tabs)

	_btn_tab_tuning = Button.new()
	_btn_tab_tuning.text = "移动与瞄准"
	_btn_tab_tuning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_tuning.add_theme_font_size_override("font_size", 12)
	_btn_tab_tuning.pressed.connect(func(): switch_tab(false))
	tabs.add_child(_btn_tab_tuning)

	_btn_tab_keys = Button.new()
	_btn_tab_keys.text = "自定义按键"
	_btn_tab_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_tab_keys.add_theme_font_size_override("font_size", 12)
	_btn_tab_keys.pressed.connect(func(): switch_tab(true))
	tabs.add_child(_btn_tab_keys)

	_build_tuning_page(root_vb)
	_build_keybinds_page(root_vb)
	switch_tab(false)

func _build_tuning_page(root_vb: VBoxContainer) -> void:
	_page_tuning = VBoxContainer.new()
	_page_tuning.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_tuning.add_theme_constant_override("separation", 8)
	root_vb.add_child(_page_tuning)

	var cs_pill := PanelContainer.new()
	cs_pill.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 6, 10, 6))
	_lbl_cs_info = HudStyles.make_label("", 11, HudStyles.ACCENT_CYAN)
	cs_pill.add_child(_lbl_cs_info)
	_page_tuning.add_child(cs_pill)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_tuning.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	scroll.add_child(list)

	var cur_group: String = ""
	for spec: Dictionary in ParkourConfig.SLIDERS:
		var grp: String = str(spec["group"])
		if grp != cur_group:
			cur_group = grp
			list.add_child(HudStyles.make_label("\n" + cur_group, 11, HudStyles.ACCENT_CYAN))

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
			_tuning_controls[k] = {"ctrl": cb, "bool": true}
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
			vl.text = (fmt % sl.value) + (" " + unit if unit != "" else "")
			sl.value_changed.connect(func(v: float):
				if float(config.get(k)) == v: return
				config.set(k, v)
				vl.text = (fmt % v) + (" " + unit if unit != "" else "")
				_update_cs_info_label()
				settings_changed.emit()
			)
			list.add_child(sl)
			_tuning_controls[k] = {"ctrl": sl, "val_lbl": vl, "fmt": fmt, "unit": unit, "bool": false}

	# Delta Force 1x Optic Selector (Rifles & SMGs)
	list.add_child(HudStyles.make_label("\n步枪 / 微冲一倍镜（三角洲热门）", 11, HudStyles.ACCENT_CYAN))
	var optic_grid := GridContainer.new()
	optic_grid.columns = 2
	optic_grid.add_theme_constant_override("h_separation", 6)
	optic_grid.add_theme_constant_override("v_separation", 6)
	list.add_child(optic_grid)
	for oid: String in WeaponSkins.OPTICS_1X:
		var ob := Button.new()
		ob.text = String(WeaponSkins.OPTIC_1X_NAMES[oid])
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 28)
		ob.add_theme_font_size_override("font_size", 12)
		ob.pressed.connect(func():
			if config.optic_1x == oid: return
			config.optic_1x = oid
			_sync_optic_buttons()
			optic_1x_changed.emit(oid)
			settings_changed.emit()
		)
		optic_grid.add_child(ob)
		_optic_buttons[oid] = ob

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_page_tuning.add_child(foot)

	var b_def := Button.new()
	b_def.text = "恢复默认参数"
	b_def.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_def.add_theme_font_size_override("font_size", 12)
	HudStyles.style_button(b_def, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	b_def.pressed.connect(func():
		config.reset_defaults()
		sync_tuning_ui()
		settings_changed.emit()
	)
	foot.add_child(b_def)

func _build_keybinds_page(root_vb: VBoxContainer) -> void:
	_page_keybinds = VBoxContainer.new()
	_page_keybinds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_keybinds.add_theme_constant_override("separation", 8)
	_page_keybinds.visible = false
	root_vb.add_child(_page_keybinds)

	_bind_tip = HudStyles.make_label(BIND_TIP, 11, HudStyles.TEXT_SOFT)
	_bind_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_keybinds.add_child(_bind_tip)

	var kb_scroll := ScrollContainer.new()
	kb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_keybinds.add_child(kb_scroll)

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
	_page_keybinds.add_child(b_kb_reset)

func set_open(open: bool) -> void:
	awaiting_rebind_action = ""
	visible = open
	if open:
		sync_tuning_ui()
		sync_rebind_buttons()

func switch_tab(show_keys: bool) -> void:
	awaiting_rebind_action = ""
	_page_tuning.visible = not show_keys
	_page_keybinds.visible = show_keys
	if show_keys:
		HudStyles.style_button(_btn_tab_tuning, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_MUTED, 6, HudStyles.GLASS_BORDER)
		HudStyles.style_button(_btn_tab_keys, HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 6)
		sync_rebind_buttons()
	else:
		HudStyles.style_button(_btn_tab_tuning, HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 6)
		HudStyles.style_button(_btn_tab_keys, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_MUTED, 6, HudStyles.GLASS_BORDER)
		sync_tuning_ui()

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

func _sync_optic_buttons() -> void:
	for oid: String in _optic_buttons.keys():
		var ob: Button = _optic_buttons[oid] as Button
		var selected := config.optic_1x == oid
		if selected:
			HudStyles.style_button(ob, HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 5)
		else:
			HudStyles.style_button(ob, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_SOFT, 5, HudStyles.GLASS_BORDER)

func _update_cs_info_label() -> void:
	var cm360: float = config.get_cm_per_360(800.0)
	var hfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(config.base_fov * 0.5)) * (16.0 / 9.0)))
	var max_hp := int(roundf(config.get_max_health()))
	_lbl_cs_info.text = "800 DPI %.1f cm/360° · HFOV %.0f°\n机动 %.1f× → 生命 %d + 护盾 100 (总 %d)" % [cm360, hfov, config.mobility, max_hp, max_hp + 100]

func sync_tuning_ui() -> void:
	_update_cs_info_label()
	_sync_optic_buttons()
	for k: String in _tuning_controls.keys():
		var item: Dictionary = _tuning_controls[k] as Dictionary
		if bool(item["bool"]):
			(item["ctrl"] as CheckBox).button_pressed = bool(config.get(k))
		else:
			var v: float = float(config.get(k))
			(item["ctrl"] as HSlider).set_value_no_signal(v)
			var u: String = str(item["unit"])
			var fmt: String = str(item["fmt"])
			(item["val_lbl"] as Label).text = (fmt % v) + (" " + u if u != "" else "")
