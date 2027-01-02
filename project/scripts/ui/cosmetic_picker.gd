extends HBoxContainer

# One compact picker even when many packs are installed. Selecting an item
# explicitly is independent of the registry order saved on another machine.
const Optics = preload("res://scripts/weapons/optic_registry.gd")
signal picked(id: String)
var _label: Label
var _menu := OptionButton.new()
var _lens := Control.new()
var _kind := ""
var _preview := ""
var _previous: Button
var _next: Button

func _init() -> void:
	add_theme_constant_override("separation", 5)
	_label = HudStyles.make_label("", 12, HudStyles.MENU_PALE)
	_label.custom_minimum_size.x = 68
	add_child(_label)
	_lens.custom_minimum_size = Vector2(32,32)
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.draw.connect(_draw_lens)
	add_child(_lens)
	_previous = _arrow("‹", -1)
	_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu.fit_to_longest_item = false
	_menu.clip_text = true
	_menu.add_theme_font_size_override("font_size", 13)
	_menu.add_theme_color_override("font_color", HudStyles.MENU_ICE)
	_menu.add_theme_stylebox_override("normal",HudStyles.make_button_style(Color("162434"),5,Color("395064"),10,4))
	_menu.get_popup().add_theme_font_size_override("font_size", 14)
	_menu.item_selected.connect(_select)
	add_child(_menu)
	_next = _arrow("›", 1)

func _arrow(label: String, direction: int) -> Button:
	var button := HudStyles.make_menu_button(self, label, 30, 17)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.x = 32
	button.pressed.connect(func(): _select(posmod(_menu.selected + direction, _menu.item_count)))
	return button

func _draw_lens() -> void:
	var center := _lens.size * 0.5
	_lens.draw_circle(center, 15.5, Color("081120"))
	_lens.draw_arc(center, 15.0, 0, TAU, 40, Color("55708b"), 1.2, true)
	Optics.draw_preview(_lens, center, 13.5, _kind, _preview)

func _select(i: int) -> void:
	if i < 0 or i >= _menu.item_count: return
	_menu.select(i)
	picked.emit(String(_menu.get_item_metadata(i)))

func show_list(caption: String, items: Array, selected: String, kind := "", inherited := "classic") -> void:
	_label.text = caption
	_menu.clear()
	_kind = kind
	_lens.visible = kind != ""
	_preview = inherited if selected == "auto" else selected
	_menu.tooltip_text = ""
	for item: Dictionary in items:
		var i := _menu.item_count
		_menu.add_item(item.name)
		_menu.set_item_metadata(i, item.id)
		var credit := String(item.get("author", ""))
		var tip := String(item.name) + ("  ·  " + credit if not credit.is_empty() else "")
		_menu.set_item_tooltip(i, tip)
		if item.id == selected:
			_menu.select(i)
			_menu.tooltip_text = tip
	_menu.disabled = items.size() < 2
	_previous.disabled = _menu.disabled
	_next.disabled = _menu.disabled
	_lens.queue_redraw()
