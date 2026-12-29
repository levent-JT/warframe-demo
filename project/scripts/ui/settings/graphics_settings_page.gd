extends VBoxContainer

# Graphics Settings Page ("画面"): Quality Presets, Vertical FOV (65-120), Delta Force 1x Optics.

signal settings_changed()
signal graphics_changed(level: int)
signal optic_1x_changed(optic_id: String)

const Quality = preload("res://scripts/core/graphics_quality.gd")
const WeaponSkins = preload("res://scripts/weapons/definitions/weapon_skins.gd")

var _config: ParkourConfig
var _quality_btns: Array[Button] = []
var _optic_buttons: Dictionary = {}
var _fov_slider: HSlider
var _fov_val_lbl: Label

func setup(cfg: ParkourConfig) -> void:
	_config = cfg
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	add_child(HudStyles.make_label("画质预设 (Forward+ Vulkan)", 12, HudStyles.ACCENT_CYAN))
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	add_child(q_row)
	for i: int in Quality.PRESET_NAMES.size():
		var qb := Button.new()
		qb.text = String(Quality.PRESET_NAMES[i])
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 36)
		qb.add_theme_font_size_override("font_size", 13)
		qb.pressed.connect(func():
			if _config.graphics_level == i:
				return
			_config.graphics_level = i
			sync_ui()
			graphics_changed.emit(i)
			settings_changed.emit()
		)
		q_row.add_child(qb)
		_quality_btns.append(qb)

	var q_hint := HudStyles.make_label("性能: 100% 渲染 + FXAA + 2K 阴影  |  满配: 133% 超采样 + 4×MSAA + 8K 阴影 + SSAO/SSIL", 11, HudStyles.TEXT_MUTED)
	q_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(q_hint)

	add_child(HudStyles.make_label("\n视野范围 (FOV)", 12, HudStyles.ACCENT_CYAN))
	var fov_row := HBoxContainer.new()
	var fov_nl := HudStyles.make_label("垂直视野 (65°–120°)", 12, HudStyles.TEXT_SOFT)
	fov_nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fov_val_lbl = HudStyles.make_label("", 12, HudStyles.ACCENT_GOLD)
	fov_row.add_child(fov_nl)
	fov_row.add_child(_fov_val_lbl)
	add_child(fov_row)

	_fov_slider = HSlider.new()
	_fov_slider.min_value = 65.0
	_fov_slider.max_value = 120.0
	_fov_slider.step = 1.0
	_fov_slider.value = _config.base_fov
	_fov_slider.value_changed.connect(func(v: float):
		if _config.base_fov == v:
			return
		_config.base_fov = v
		sync_ui()
		settings_changed.emit()
	)
	add_child(_fov_slider)

	add_child(HudStyles.make_label("\n步枪 / 微冲一倍镜（三角洲热门）", 12, HudStyles.ACCENT_CYAN))
	var optic_grid := GridContainer.new()
	optic_grid.columns = 2
	optic_grid.add_theme_constant_override("h_separation", 6)
	optic_grid.add_theme_constant_override("v_separation", 6)
	add_child(optic_grid)
	for oid: String in WeaponSkins.OPTICS_1X:
		var ob := Button.new()
		ob.text = String(WeaponSkins.OPTIC_1X_NAMES[oid])
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 32)
		ob.add_theme_font_size_override("font_size", 12)
		ob.pressed.connect(func():
			if _config.optic_1x == oid:
				return
			_config.optic_1x = oid
			sync_ui()
			optic_1x_changed.emit(oid)
			settings_changed.emit()
		)
		optic_grid.add_child(ob)
		_optic_buttons[oid] = ob

func sync_ui() -> void:
	for i: int in _quality_btns.size():
		HudStyles.style_crimson_toggle(_quality_btns[i], _config.graphics_level == i)
	_fov_slider.set_value_no_signal(_config.base_fov)
	var hfov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(_config.base_fov * 0.5)) * (16.0 / 9.0)))
	_fov_val_lbl.text = "%.0f°  (16:9 HFOV %.0f°)" % [_config.base_fov, hfov]
	for oid: String in _optic_buttons.keys():
		HudStyles.style_crimson_toggle(_optic_buttons[oid] as Button, _config.optic_1x == oid)
