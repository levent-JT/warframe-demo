extends VBoxContainer

signal requested(address: String, port: int)
signal back()

const Wire = preload("res://scripts/network/room_protocol.gd")
var _address := LineEdit.new()
var _port := LineEdit.new()
var _status: Label
var _join: Button
var _back: Button

func setup() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 14)
	add_child(HudStyles.make_label("在线模式     /     蒙德城", 24, HudStyles.MENU_ICE))
	add_child(HudStyles.make_label("自由混战    ·    最多 12 人    ·    先到 15 分", 16, HudStyles.MENU_PALE))
	add_child(HudStyles.make_label("开火暴露 3 秒   ·   移动毒圈   ·   击杀回满生命", 14, HudStyles.MENU_MUTED))
	var labels := HBoxContainer.new()
	var ip_label := HudStyles.make_label("服务器 IP", 15, HudStyles.MENU_PALE)
	ip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var port_label := HudStyles.make_label("UDP 端口", 15, HudStyles.MENU_PALE)
	port_label.custom_minimum_size.x = 104
	labels.add_child(ip_label)
	labels.add_child(port_label)
	add_child(labels)
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 12)
	add_child(fields)
	_address.text = "127.0.0.1"
	_address.max_length = 45
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_port.text = str(Wire.PORT)
	_port.max_length = 5
	_port.custom_minimum_size.x = 104
	for field in [_address, _port]:
		field.custom_minimum_size.y = 46
		field.add_theme_font_size_override("font_size", 18)
		field.text_submitted.connect(func(_text): _submit())
		fields.add_child(field)
	_status = HudStyles.make_label("", 14, HudStyles.MENU_ICE)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 44
	add_child(_status)
	_join = HudStyles.make_menu_button(self, "加入房间", 54, 18)
	_join.pressed.connect(_submit)
	_back = HudStyles.make_menu_button(self, "返回主菜单", 44, 15)
	_back.pressed.connect(back.emit)
	status(false, "")

func status(waiting: bool, hint: String) -> void:
	_address.editable = not waiting
	_port.editable = not waiting
	_join.disabled = waiting
	_join.text = "正在连接…" if waiting else "加入房间"
	_back.text = "取消连接" if waiting else "返回主菜单"
	_status.text = hint if hint != "" else "本机测试使用 127.0.0.1。加入后按 Esc 离开。"

func _submit() -> void:
	if _join.disabled: return
	var address := _address.text.strip_edges()
	var port := _port.text.to_int()
	if not address.is_valid_ip_address() or not _port.text.is_valid_int() or port < 1 or port > 65535:
		status(false, "请输入有效 IP 和 1 到 65535 之间的端口号")
		return
	status(true, "正在等待服务器确认出生点…")
	requested.emit(address, port)
