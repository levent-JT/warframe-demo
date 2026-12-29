extends VBoxContainer

# Audio Settings Page ("声音"): Master Volume, SFX Volume, Mute Toggle & Preview Click.

signal audio_changed()
signal audio_test_requested()
signal settings_changed()

var _config: ParkourConfig
var _chk_mute: CheckBox
var _sl_master: HSlider
var _lbl_master: Label
var _sl_sfx: HSlider
var _lbl_sfx: Label

func setup(cfg: ParkourConfig) -> void:
	_config = cfg
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	add_child(HudStyles.make_label("音频混音控制", 12, HudStyles.ACCENT_CYAN))

	_chk_mute = CheckBox.new()
	_chk_mute.text = "全部静音"
	_chk_mute.add_theme_font_size_override("font_size", 13)
	_chk_mute.add_theme_color_override("font_color", HudStyles.TEXT_PRIMARY)
	_chk_mute.toggled.connect(func(v: bool):
		_config.muted = v
		audio_changed.emit()
		settings_changed.emit()
	)
	add_child(_chk_mute)

	var m_row := HBoxContainer.new()
	var m_lbl := HudStyles.make_label("主音量", 12, HudStyles.TEXT_SOFT)
	m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_master = HudStyles.make_label("100%", 12, HudStyles.ACCENT_GOLD)
	m_row.add_child(m_lbl)
	m_row.add_child(_lbl_master)
	add_child(m_row)

	_sl_master = HSlider.new()
	_sl_master.min_value = 0.0
	_sl_master.max_value = 1.0
	_sl_master.step = 0.05
	_sl_master.value_changed.connect(func(v: float):
		_config.master_volume = v
		_lbl_master.text = "%d%%" % roundi(_config.master_volume * 100.0)
		audio_changed.emit()
		settings_changed.emit()
	)
	add_child(_sl_master)

	var s_row := HBoxContainer.new()
	var s_lbl := HudStyles.make_label("战斗与跑酷音效音量", 12, HudStyles.TEXT_SOFT)
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_sfx = HudStyles.make_label("100%", 12, HudStyles.ACCENT_GOLD)
	s_row.add_child(s_lbl)
	s_row.add_child(_lbl_sfx)
	add_child(s_row)

	_sl_sfx = HSlider.new()
	_sl_sfx.min_value = 0.0
	_sl_sfx.max_value = 1.0
	_sl_sfx.step = 0.05
	_sl_sfx.value_changed.connect(func(v: float):
		_config.sfx_volume = v
		_lbl_sfx.text = "%d%%" % roundi(_config.sfx_volume * 100.0)
		audio_changed.emit()
		settings_changed.emit()
	)
	add_child(_sl_sfx)

	var btn_test := Button.new()
	btn_test.text = "试听当前音效音量"
	btn_test.custom_minimum_size = Vector2(0, 34)
	btn_test.add_theme_font_size_override("font_size", 13)
	HudStyles.style_button(btn_test, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, HudStyles.TEXT_PRIMARY, 6, HudStyles.GLASS_BORDER)
	btn_test.pressed.connect(audio_test_requested.emit)
	add_child(btn_test)

func sync_ui() -> void:
	_chk_mute.set_pressed_no_signal(_config.muted)
	_sl_master.set_value_no_signal(_config.master_volume)
	_lbl_master.text = "%d%%" % roundi(_config.master_volume * 100.0)
	_sl_sfx.set_value_no_signal(_config.sfx_volume)
	_lbl_sfx.text = "%d%%" % roundi(_config.sfx_volume * 100.0)
