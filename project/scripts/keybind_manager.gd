class_name KeybindManager
extends RefCounted

# Persistent Custom Keybinding Manager supporting ANY keyboard key OR mouse button (including Side MB4/MB5).
# Persists strictly inside workspace (user:// -> tools/godot/appdata/...).

const SAVE_PATH := "user://wargame_settings.json"

# Ordered list of rebindable actions with Chinese labels and user-preferred defaults
const ACTION_DEFS := [
	{"id": "move_forward", "label": "前进", "type": "key", "code": KEY_W},
	{"id": "move_back", "label": "后退", "type": "key", "code": KEY_S},
	{"id": "move_left", "label": "左移", "type": "key", "code": KEY_A},
	{"id": "move_right", "label": "右移", "type": "key", "code": KEY_D},
	{"id": "jump", "label": "跳跃 / 二段跳 / 蹬墙跳", "type": "key", "code": KEY_SPACE},
	{"id": "crouch_slide", "label": "蹲下 / 滑铲 (+跳=子弹跳)", "type": "key", "code": KEY_ALT},
	{"id": "crouch_toggle", "label": "切换蹲下", "type": "key", "code": KEY_C},
	{"id": "roll", "label": "翻滚 (地面/空中0延迟)", "type": "key", "code": KEY_CTRL},
	{"id": "sprint", "label": "冲刺", "type": "key", "code": KEY_SHIFT},
	{"id": "melee", "label": "近战 / 旋风斩 / 空中下砸", "type": "key", "code": KEY_E},
	{"id": "fire", "label": "开火 (瞬时打断近战)", "type": "mouse", "code": MOUSE_BUTTON_LEFT},
	{"id": "aim", "label": "瞄准 / 滑翔 / 贴墙吸附", "type": "mouse", "code": MOUSE_BUTTON_RIGHT},
	{"id": "reload", "label": "换弹 (随时可移动打断)", "type": "key", "code": KEY_R},
	{"id": "weapon_1", "label": "主武器 1 (MK-18 突击卡宾)", "type": "key", "code": KEY_1},
	{"id": "weapon_2", "label": "主武器 2 (M870 战术霰弹)", "type": "key", "code": KEY_2},
	{"id": "weapon_3", "label": "主武器 3 (CAR-9 战术冲锋枪)", "type": "key", "code": KEY_3},
	{"id": "toggle_autosprint", "label": "切换自动冲刺", "type": "key", "code": KEY_V},
	{"id": "reset_pos", "label": "回到出生点", "type": "key", "code": KEY_BACKSPACE},
]

# Active bindings: action_id -> {"type": "key"|"mouse", "code": int}
var bindings: Dictionary = {}

func _init() -> void:
	reset_defaults()

func reset_defaults() -> void:
	bindings.clear()
	for d in ACTION_DEFS:
		bindings[d["id"]] = {"type": d["type"], "code": int(d["code"])}

func set_binding(action_id: String, bind_type: String, code: int) -> void:
	bindings[action_id] = {"type": bind_type, "code": code}

func matches_event(action_id: String, event: InputEvent) -> bool:
	if not bindings.has(action_id):
		return false
	var b: Dictionary = bindings[action_id]
	if b["type"] == "key" and event is InputEventKey:
		var ke := event as InputEventKey
		return ke.physical_keycode == int(b["code"])
	if b["type"] == "mouse" and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == int(b["code"])
	return false

func is_action_pressed(action_id: String) -> bool:
	if not bindings.has(action_id):
		return false
	var b: Dictionary = bindings[action_id]
	if b["type"] == "key":
		return Input.is_physical_key_pressed(int(b["code"]))
	if b["type"] == "mouse":
		return Input.is_mouse_button_pressed(int(b["code"]))
	return false

func get_binding_label(action_id: String) -> String:
	if not bindings.has(action_id):
		return "?"
	var b: Dictionary = bindings[action_id]
	var code := int(b["code"])
	if b["type"] == "mouse":
		match code:
			MOUSE_BUTTON_LEFT: return "左键"
			MOUSE_BUTTON_RIGHT: return "右键"
			MOUSE_BUTTON_MIDDLE: return "中键"
			MOUSE_BUTTON_XBUTTON1: return "侧键4"
			MOUSE_BUTTON_XBUTTON2: return "侧键5"
			_: return "鼠标%d" % code
	match code:
		KEY_ALT: return "Alt"
		KEY_CTRL: return "Ctrl"
		KEY_SHIFT: return "Shift"
		KEY_SPACE: return "Space"
		KEY_BACKSPACE: return "Backspace"
		KEY_CAPSLOCK: return "Caps"
		KEY_TAB: return "Tab"
		_:
			var s := OS.get_keycode_string(code)
			return s if s != "" else "Key%d" % code

func save_all(config: ParkourConfig) -> void:
	var data := {
		"bindings": bindings,
		"config": config.to_dict(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func load_all(config: ParkourConfig) -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d := parsed as Dictionary
	if d.has("bindings") and d["bindings"] is Dictionary:
		var saved_b: Dictionary = d["bindings"]
		for k in saved_b.keys():
			if bindings.has(k) and saved_b[k] is Dictionary:
				var entry: Dictionary = saved_b[k]
				if entry.has("type") and entry.has("code"):
					bindings[k] = {"type": str(entry["type"]), "code": int(entry["code"])}
	if d.has("config") and d["config"] is Dictionary:
		config.from_dict(d["config"])
