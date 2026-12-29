extends VBoxContainer

# Keybinds Settings Page ("按键"):
# Full keyboard & mouse (including side MB4/MB5) rebinding, Delete/[x] clear to unbound,
# automatic conflict swap, and reset defaults.

signal keybinds_changed()
signal settings_changed()

const BIND_TIP := "点击按钮后按键或鼠标键（含侧键 4/5）。按 Delete 或点 [×] 清空，Esc 取消。"

var _keybinds: KeybindManager
var awaiting_rebind_action: String = ""
var _bind_tip: Label
var _rebind_buttons: Dictionary = {}

func setup(kb: KeybindManager) -> void:
	_keybinds = kb
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)

	_bind_tip = HudStyles.make_label(BIND_TIP, 11, HudStyles.TEXT_SOFT)
	_bind_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_bind_tip)

	var kb_scroll := ScrollContainer.new()
	kb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(kb_scroll)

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
			sync_ui()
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
			_keybinds.clear_binding(aid)
			_bind_tip.text = "已清空  %s（未绑定）" % str(def["label"])
			sync_ui()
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
		_keybinds.reset_defaults()
		_bind_tip.text = BIND_TIP
		sync_ui()
		keybinds_changed.emit()
		settings_changed.emit()
	)
	add_child(b_kb_reset)

func cancel_capture() -> void:
	awaiting_rebind_action = ""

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
			sync_ui()
			return true
		if ke.physical_keycode == KEY_DELETE:
			var action := awaiting_rebind_action
			_keybinds.clear_binding(action)
			awaiting_rebind_action = ""
			sync_ui()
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
	var other := _keybinds.swap_binding(action, kind, code)
	awaiting_rebind_action = ""
	sync_ui()
	_bind_tip.text = "已绑定  " + _binding_description(action)
	if not other.is_empty():
		_bind_tip.text = "已互换  %s  ↔  %s" % [_binding_description(action), _binding_description(other)]
	keybinds_changed.emit()
	settings_changed.emit()

func _binding_description(action: String) -> String:
	for definition: Dictionary in KeybindManager.ACTION_DEFS:
		if definition.id == action:
			return "%s [%s]" % [definition.label, _keybinds.get_binding_label(action)]
	return action

func sync_ui() -> void:
	for aid: String in _rebind_buttons.keys():
		var btn: Button = _rebind_buttons[aid] as Button
		if awaiting_rebind_action == aid:
			btn.text = "[ 请按键… ]"
			HudStyles.style_button(btn, HudStyles.ACCENT_CRIMSON, HudStyles.ACCENT_CRIMSON_HOVER, HudStyles.ACCENT_CRIMSON_PRESS, HudStyles.TEXT_PRIMARY, 5)
		else:
			btn.text = _keybinds.get_binding_label(aid)
			var empty := _keybinds.is_unbound(aid)
			var text_col := HudStyles.TEXT_MUTED if empty else HudStyles.TEXT_PRIMARY
			HudStyles.style_button(btn, HudStyles.BTN_GLASS_BG, HudStyles.BTN_GLASS_HOVER, HudStyles.BTN_GLASS_PRESS, text_col, 5, HudStyles.GLASS_BORDER)
