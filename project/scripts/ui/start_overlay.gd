class_name StartOverlay
extends ColorRect

signal resume_requested()
signal open_keybinds_requested()
signal launch(id: int)
signal graphics(level: int)
signal appearance(id: String)
const Roster = preload("res://scripts/characters/roster.gd")
const Quality = preload("res://scripts/core/graphics_quality.gd")
var HEROES := Roster.NAMES.keys()
var _heroes: Array[Button] = []
var _display: Control
var studio := true
var spinning := false
var _backdrop: Button
var _rotate: Button
var _title: Label
var _number: Label
var _drag := false
signal cycle_weapon(step: int)
signal toggle_sniper_skin()
signal toggle_optic_1x()
var _weapon_label: Label
var _skin_btn: Button
var _optic_btn: Button
signal preview_turn(radians: float)
signal preview_zoom(amount: float)
signal preview_reset()

const Maps = preload("res://scripts/world/circuit_maps.gd")
const INK := Color("101722")
const ICE := Color("73ebea")
const PALE := Color("b9c9da")
var _keys: Label
var _mode: Label
var _tip: Label
var _play: Button
var _buttons: Array[Button] = []
var _levels: Array[Button] = []
var _selected := 1
var _current := 1
var _started := false
var _won := false

func setup() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.01,0.025,0.05,0.07)
	var side := PanelContainer.new()
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = 522
	side.add_theme_stylebox_override("panel",HudStyles.make_pill_style(Color("0c1421f4"),Color("304150"),0,32,12))
	add_child(side)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation",6)
	side.add_child(stack)
	stack.add_child(HudStyles.make_label("W A R G A M E       /       P A R K O U R",14,ICE))
	_mode = HudStyles.make_label("",28,Color.WHITE)
	stack.add_child(_mode)
	stack.add_child(HudStyles.make_label("出战角色",13,PALE))
	var cast := GridContainer.new()
	cast.columns = 3
	cast.add_theme_constant_override("h_separation",8)
	cast.add_theme_constant_override("v_separation",5)
	stack.add_child(cast)
	for i in HEROES.size():
		var entry := _button(cast,Roster.NAMES[HEROES[i]],32,14)
		entry.pressed.connect(_choose_hero.bind(HEROES[i]))
		_heroes.append(entry)
	stack.add_child(HudStyles.make_label("地图",13,PALE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",5)
	stack.add_child(grid)
	_buttons.resize(Maps.NAMES.size())
	var grid_max := mini(11, Maps.NAMES.size())
	for i in range(1, grid_max):
		var btn := _button(grid, "%02d     %s" % [i,Maps.NAMES[i]],34,14)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_select.bind(i))
		_buttons[i] = btn
	for i in range(grid_max, Maps.NAMES.size()):
		var feat := _button(stack, "%02d     %s     /     原神实景大地图" % [i,Maps.NAMES[i]],36,14)
		feat.pressed.connect(_select.bind(i))
		_buttons[i] = feat
	_buttons[0] = _button(stack,"自由训练场     /     试枪与跑酷",32,14)
	_buttons[0].pressed.connect(_select.bind(0))
	_tip = HudStyles.make_label("",14,ICE)
	stack.add_child(_tip)
	stack.add_child(HudStyles.make_label("画质",13,PALE))
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation",8)
	stack.add_child(levels)
	for i in Quality.PRESET_NAMES.size():
		var btn := _button(levels,Quality.PRESET_NAMES[i],34,14)
		btn.pressed.connect(_quality.bind(i))
		_levels.append(btn)
	_keys = HudStyles.make_label("",13,PALE)
	_keys.add_theme_constant_override("line_spacing",4)
	stack.add_child(_keys)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",9)
	stack.add_child(row)
	_play = _button(row,"",48,16)
	_play.size_flags_stretch_ratio = 1.5
	HudStyles.style_button(_play,ICE,Color("acfdf1"),Color("5dcece"),INK,5)
	_play.pressed.connect(_launch)
	var tuning := _button(row,"设置   Tab",48,15)
	tuning.pressed.connect(open_keybinds_requested.emit)
	_display = Control.new()
	_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	_display.offset_left = 522
	_display.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_display.gui_input.connect(_rotate_preview)
	add_child(_display)
	var guns := HBoxContainer.new()
	guns.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	guns.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guns.offset_top = 22
	guns.offset_bottom = 66
	guns.add_theme_constant_override("separation",4)
	_display.add_child(guns)
	var prev := _button(guns,"<",42)
	prev.custom_minimum_size.x = 52
	prev.pressed.connect(cycle_weapon.emit.bind(-1))
	var tag := PanelContainer.new()
	tag.custom_minimum_size.x = 320
	tag.add_theme_stylebox_override("panel",HudStyles.make_pill_style(Color("101c2af4"),Color("475b6a"),5,10,4))
	guns.add_child(tag)
	_weapon_label = HudStyles.make_label("",16,ICE)
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(_weapon_label)
	var next := _button(guns,">",42)
	next.custom_minimum_size.x = 52
	next.pressed.connect(cycle_weapon.emit.bind(1))
	var nameplate := VBoxContainer.new()
	nameplate.position = Vector2(42,103)
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(nameplate)
	_number = HudStyles.make_label("",15,ICE)
	_title = HudStyles.make_label("",40,Color.WHITE)
	for item in [_number,_title]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_constant_override("outline_size",3)
		item.add_theme_color_override("font_outline_color",Color("091c2c69"))
		nameplate.add_child(item)
	var controls := HBoxContainer.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	controls.offset_top = -86
	controls.offset_bottom = -46
	controls.add_theme_constant_override("separation",12)
	_display.add_child(controls)
	_backdrop = _button(controls,"切换场景",40)
	_backdrop.custom_minimum_size.x = 107
	_backdrop.pressed.connect(func(): set_studio(not studio))
	_rotate = _button(controls,"自动旋转",40)
	_rotate.custom_minimum_size.x = 107
	_rotate.pressed.connect(func(): set_spin(not spinning))
	_skin_btn = _button(controls,"皮肤: %s" % WeaponSpecs.LANCE_SKIN_NAMES[WeaponSpecs.lance_skin],40,14)
	_skin_btn.custom_minimum_size.x = 166
	_skin_btn.visible = false
	_skin_btn.pressed.connect(toggle_sniper_skin.emit)
	_optic_btn = _button(controls,"一倍镜: %s" % WeaponSpecs.OPTIC_1X_NAMES[WeaponSpecs.optic_1x],40,14)
	_optic_btn.custom_minimum_size.x = 166
	_optic_btn.visible = false
	_optic_btn.pressed.connect(toggle_optic_1x.emit)
	var hint := HudStyles.make_label("拖动旋转    ·    滚轮缩放    ·    双击复位",14,PALE)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top -= 12
	hint.offset_bottom -= 12
	hint.add_theme_constant_override("outline_size",5)
	hint.add_theme_color_override("font_outline_color",Color("172132"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(hint)
	refresh(1,1,null)

func show_weapon(id: String,kb: KeybindManager) -> void:
	var slot := WeaponSpecs.GUN_ORDER.find(id)+1
	var code := kb.get_binding_label("weapon_%d" % slot)
	var info: Dictionary = WeaponSpecs.STATS[id]
	_weapon_label.text = "[%s]    %s    /    %d 发" % [code,WeaponSpecs.get_gun_title(id),info.mag]
	if _skin_btn != null:
		_skin_btn.visible = (id == "lance")
		var skin_name: String = WeaponSpecs.LANCE_SKIN_NAMES.get(WeaponSpecs.lance_skin, WeaponSpecs.lance_skin)
		_skin_btn.text = "皮肤: %s" % skin_name
		_style(_skin_btn, WeaponSpecs.lance_skin == "m200_phantom")
	if _optic_btn != null:
		_optic_btn.visible = WeaponSpecs.uses_optic_1x(id)
		var optic_name: String = WeaponSpecs.OPTIC_1X_NAMES.get(WeaponSpecs.optic_1x, WeaponSpecs.optic_1x)
		_optic_btn.text = "一倍镜: %s" % optic_name
		_style(_optic_btn, true)

func set_studio(enabled: bool) -> void:
	studio = enabled
	_backdrop.text = "切换场景" if studio else "展示棚"

func set_spin(enabled: bool) -> void:
	spinning = enabled
	_rotate.text = "暂停旋转" if enabled else "自动旋转"
	_style(_rotate,enabled)

func show_inspection(value: bool) -> void:
	_display.visible = value
	if not value:
		_drag = false
		set_spin(false)

func _rotate_preview(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			if _drag: set_spin(false)
			if event.double_click: preview_reset.emit()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			preview_zoom.emit(0.18 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -0.18)
	elif event is InputEventMouseMotion and _drag:
		preview_turn.emit(event.relative.x*0.009)

func _button(parent: Control, caption: String, h: int, font_sz: int = 16) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0,h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",font_sz)
	_style(b,false)
	parent.add_child(b)
	return b

func _style(b: Button, selected: bool) -> void:
	var pad_v := 3 if b.custom_minimum_size.y <= 38 else 6
	var border := ICE if selected else Color("354154")
	var normal_bg := Color("183f49") if selected else Color("1d293a")
	var text_col := ICE if selected else Color.WHITE
	b.add_theme_stylebox_override("normal",HudStyles.make_button_style(normal_bg,5,border,10,pad_v))
	b.add_theme_stylebox_override("hover",HudStyles.make_button_style(Color("285262"),5,border,10,pad_v))
	b.add_theme_stylebox_override("pressed",HudStyles.make_button_style(Color("29606b"),5,border,10,pad_v))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.add_theme_color_override("font_color",text_col)
	b.add_theme_color_override("font_hover_color",text_col)
	b.add_theme_color_override("font_pressed_color",text_col)

func refresh(id: int,level: int,round_state) -> void:
	_current = id
	_started = round_state!=null and round_state.seconds>0
	_won = round_state!=null and round_state.winner>=0
	_mode.text = "六人混战    /    离线" if not _started else "对局暂停"
	if _won:
		_mode.text = "%s  获胜" % round_state.NAMES[round_state.winner]
	_select(id)
	for i in _levels.size():
		_style(_levels[i],i==level)

const TITLE_SUB := {
	"aha": "欢愉 · 阿哈", "firefly": "星穹铁道 · 流萤", "kafka": "星穹铁道 · 卡芙卡", "acheron": "星穹铁道 · 黄泉",
	"keqing": "原神 · 刻晴", "nahida": "原神 · 纳西妲", "furina": "原神 · 芙宁娜", "raiden": "原神 · 雷电将军", "hutao": "原神 · 胡桃"
}

func highlight_hero(id: String) -> void:
	_title.text = String(TITLE_SUB.get(id, Roster.NAMES.get(id, id)))
	var idx: int = HEROES.find(id)
	_number.text = "NO.  %02d     /     %02d" % [maxi(1, idx + 1), HEROES.size()]
	_number.add_theme_color_override("font_color", Roster.ACCENT.get(id, ICE))
	for i in HEROES.size():
		_style(_heroes[i], HEROES[i] == id)

func _choose_hero(id: String) -> void:
	highlight_hero(id)
	appearance.emit(id)

func _quality(level: int) -> void:
	for i in _levels.size():
		_style(_levels[i],i==level)
	graphics.emit(level)

func _select(id: int) -> void:
	_selected = id
	for i in _buttons.size():
		_style(_buttons[i],i==id)
	var caption := "1 人 + 5 AI   ·   先到 15 分" if id>0 else "自由训练"
	_tip.text = caption+"     /     "+Maps.TIPS[id]
	if id==_current and _started:
		_play.text = "再来一局" if _won else "继续对局"
	else:
		_play.text = "进入训练场" if id==0 else "开始混战"
		if _started and not _won:
			_play.text = "结束本局并切图"

func _launch() -> void:
	if _selected!=_current or _won:
		launch.emit(_selected)
	resume_requested.emit()

func refresh_keybinds(kb: KeybindManager) -> void:
	_keys.text = "%s + %s  子弹跳     %s  翻滚     %s  近战\n%s  切换视角     %s  换肩     滚轮  切换 %d 把枪" % [
		kb.get_binding_label("crouch_slide"),kb.get_binding_label("jump"),kb.get_binding_label("roll"),
		kb.get_binding_label("melee"),kb.get_binding_label("perspective"),kb.get_binding_label("shoulder"),WeaponSpecs.GUN_ORDER.size()]
