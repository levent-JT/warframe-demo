extends VBoxContainer

# Sensitivity & Movement Feel Settings Page ("灵敏度"):
# CS2 Mouse Sensitivity, ADS Zoom Ratio, Auto-Sprint, Mobility readout & Defaults reset.

signal settings_changed()
signal reset_all_requested()

const SENS_SPECS := [
	{"key": "cs_sensitivity", "label": "CS2 鼠标灵敏度 (m_yaw=0.022°)", "group": "鼠标瞄准", "min": 0.1, "max": 6.0, "step": 0.01, "unit": ""},
	{"key": "cs_zoom_ratio", "label": "开镜灵敏度倍率", "group": "鼠标瞄准", "min": 0.4, "max": 1.5, "step": 0.02, "unit": "×"},
	{"key": "auto_sprint", "label": "自动冲刺 (V 键亦可切换)", "group": "移动手感", "bool": true},
	{"key": "mobility", "label": "当前出战机动性 (亦可于「配装」按方案保存)", "group": "移动手感", "min": ParkourConfig.MOBILITY_MIN, "max": ParkourConfig.MOBILITY_MAX, "step": ParkourConfig.MOBILITY_STEP, "unit": "×"},
]

var _config: ParkourConfig
var _lbl_cs_info: Label
var _controls: Dictionary = {}

func setup(cfg: ParkourConfig) -> void:
	_config = cfg
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	var cs_pill := PanelContainer.new()
	cs_pill.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 6, 10, 6))
	_lbl_cs_info = HudStyles.make_label("", 11, HudStyles.ACCENT_CYAN)
	cs_pill.add_child(_lbl_cs_info)
	add_child(cs_pill)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var cur_group := ""
	for spec: Dictionary in SENS_SPECS:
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
			cb.button_pressed = bool(_config.get(k))
			cb.toggled.connect(func(v: bool):
				_config.set(k, v)
				settings_changed.emit()
			)
			list.add_child(cb)
			_controls[k] = {"ctrl": cb, "bool": true}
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
			sl.value = float(_config.get(k))
			var unit: String = str(spec["unit"])
			var step_val: float = float(spec["step"])
			var fmt: String = "%.2f" if step_val < 0.1 else ("%.1f" if step_val < 1.0 else "%.0f")
			sl.value_changed.connect(func(v: float):
				if float(_config.get(k)) == v:
					return
				_config.set(k, v)
				vl.text = (fmt % float(_config.get(k))) + (" " + unit if unit != "" else "")
				_update_info_label()
				settings_changed.emit()
			)
			list.add_child(sl)
			_controls[k] = {"ctrl": sl, "val_lbl": vl, "fmt": fmt, "unit": unit, "bool": false}

	var b_def := Button.new()
	b_def.text = "恢复默认灵敏度与画面/声音参数"
	b_def.add_theme_font_size_override("font_size", 12)
	HudStyles.style_button(b_def, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	b_def.pressed.connect(reset_all_requested.emit)
	add_child(b_def)

func _update_info_label() -> void:
	var cm360: float = _config.get_cm_per_360(800.0)
	var hfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(_config.base_fov * 0.5)) * (16.0 / 9.0)))
	var max_hp := int(roundf(_config.get_max_health()))
	_lbl_cs_info.text = "800 DPI %.1f cm/360° · HFOV %.0f°\n当前机动 %.1f× → 生命 %d + 护盾 100 (总 %d)" % [cm360, hfov, _config.mobility, max_hp, max_hp + 100]

func sync_ui() -> void:
	_update_info_label()
	for k: String in _controls.keys():
		var item: Dictionary = _controls[k] as Dictionary
		if bool(item["bool"]):
			(item["ctrl"] as CheckBox).set_pressed_no_signal(bool(_config.get(k)))
		else:
			var v: float = float(_config.get(k))
			(item["ctrl"] as HSlider).set_value_no_signal(v)
			var u: String = str(item["unit"])
			var fmt: String = str(item["fmt"])
			(item["val_lbl"] as Label).text = (fmt % v) + (" " + u if u != "" else "")
