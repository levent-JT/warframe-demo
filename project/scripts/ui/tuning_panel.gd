class_name TuningPanel
extends PanelContainer

# Thin 4-Tab Unified Configuration Center ("配置"):
# Composes modular pages from ui/settings/ (画面 / 灵敏度 / 声音 / 按键).

signal close_requested()
signal settings_changed()
signal graphics_changed(level: int)
signal audio_changed()
signal audio_test_requested()
signal keybinds_changed()
signal optic_1x_changed(optic_id: String)

const GraphicsPage = preload("res://scripts/ui/settings/graphics_settings_page.gd")
const SensitivityPage = preload("res://scripts/ui/settings/sensitivity_settings_page.gd")
const AudioPage = preload("res://scripts/ui/settings/audio_settings_page.gd")
const KeybindsPage = preload("res://scripts/ui/settings/keybinds_settings_page.gd")

var config: ParkourConfig
var keybinds: KeybindManager

var awaiting_rebind_action: String:
	get: return _keybinds_page.awaiting_rebind_action if _keybinds_page != null else ""
	set(v):
		if _keybinds_page != null:
			_keybinds_page.awaiting_rebind_action = v

var _pages: Array[Control] = []
var _tab_btns: Array[Button] = []
var _active_tab: int = 0
var _graphics_page: GraphicsPage
var _sens_page: SensitivityPage
var _audio_page: AudioPage
var _keybinds_page: KeybindsPage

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
	btn_close.pressed.connect(close_requested.emit)
	hdr.add_child(btn_close)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root_vb.add_child(tabs)
	for i: int in 4:
		var tb := Button.new()
		tb.text = ["画面", "灵敏度", "声音", "按键"][i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 32)
		tb.add_theme_font_size_override("font_size", 13)
		tb.pressed.connect(switch_tab_index.bind(i))
		tabs.add_child(tb)
		_tab_btns.append(tb)

	_graphics_page = GraphicsPage.new()
	_graphics_page.setup(config)
	_graphics_page.graphics_changed.connect(graphics_changed.emit)
	_graphics_page.optic_1x_changed.connect(optic_1x_changed.emit)
	_graphics_page.settings_changed.connect(func():
		_sens_page.sync_ui()
		settings_changed.emit()
	)
	root_vb.add_child(_graphics_page)

	_sens_page = SensitivityPage.new()
	_sens_page.setup(config)
	_sens_page.settings_changed.connect(settings_changed.emit)
	_sens_page.reset_all_requested.connect(func():
		config.reset_defaults()
		sync_tuning_ui()
		audio_changed.emit()
		settings_changed.emit()
	)
	root_vb.add_child(_sens_page)

	_audio_page = AudioPage.new()
	_audio_page.setup(config)
	_audio_page.audio_changed.connect(audio_changed.emit)
	_audio_page.audio_test_requested.connect(audio_test_requested.emit)
	_audio_page.settings_changed.connect(settings_changed.emit)
	root_vb.add_child(_audio_page)

	_keybinds_page = KeybindsPage.new()
	_keybinds_page.setup(keybinds)
	_keybinds_page.keybinds_changed.connect(keybinds_changed.emit)
	_keybinds_page.settings_changed.connect(settings_changed.emit)
	root_vb.add_child(_keybinds_page)

	_pages = [_graphics_page, _sens_page, _audio_page, _keybinds_page]
	switch_tab_index(0)

func set_open(open: bool) -> void:
	_keybinds_page.cancel_capture()
	visible = open
	if open:
		sync_tuning_ui()

func switch_tab_index(idx: int) -> void:
	_keybinds_page.cancel_capture()
	_active_tab = clampi(idx, 0, _pages.size() - 1)
	for i: int in _pages.size():
		_pages[i].visible = (i == _active_tab)
		HudStyles.style_crimson_toggle(_tab_btns[i], i == _active_tab, 6)
	sync_tuning_ui()

func switch_tab(show_keys: bool) -> void:
	switch_tab_index(3 if show_keys else 0)

func try_capture_rebind(event: InputEvent) -> bool:
	return _keybinds_page.try_capture_rebind(event)

func sync_tuning_ui() -> void:
	_graphics_page.sync_ui()
	_sens_page.sync_ui()
	_audio_page.sync_ui()
	_keybinds_page.sync_ui()

func get_tab_count() -> int:
	return _tab_btns.size()

func get_tab_label(idx: int) -> String:
	return _tab_btns[idx].text if idx >= 0 and idx < _tab_btns.size() else ""
