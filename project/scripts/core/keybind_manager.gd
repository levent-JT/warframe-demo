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
	{"id": "weapon_1", "label": "主武器 1 · AWP (狙击枪)", "type": "key", "code": KEY_1},
	{"id": "weapon_2", "label": "主武器 2 · 巴雷特 (狙击枪)", "type": "key", "code": KEY_2},
	{"id": "weapon_3", "label": "主武器 3 · M4 (步枪)", "type": "key", "code": KEY_3},
	{"id": "weapon_4", "label": "主武器 4 · AK (步枪)", "type": "key", "code": KEY_4},
	{"id": "weapon_5", "label": "主武器 5 · WSP (微冲)", "type": "key", "code": KEY_5},
	{"id": "weapon_6", "label": "主武器 6 · 圣装丧钟 (特殊步枪)", "type": "key", "code": KEY_6},
	{"id": "weapon_7", "label": "主武器 7 · 拉特龙 (特殊步枪)", "type": "key", "code": KEY_7},
	{"id": "weapon_8", "label": "主武器 8 · 弓箭 (蓄力弓)", "type": "key", "code": KEY_8},
	{"id": "weapon_9", "label": "主武器 9 · 智慧手枪 (自瞄)", "type": "key", "code": KEY_9},
	{"id": "weapon_10", "label": "副武器 0 · 沙漠之鹰", "type": "key", "code": KEY_0},
	{"id": "weapon_11", "label": "副武器 - · 弗里斯 (全自动)", "type": "key", "code": KEY_MINUS},
	{"id": "weapon_12", "label": "副武器 = · 格洛克 (三连发)", "type": "key", "code": KEY_EQUAL},
	{"id": "perspective", "label": "切换第三 / 第一人称", "type": "key", "code": KEY_F},
	{"id": "shoulder", "label": "左右换肩", "type": "key", "code": KEY_Q},
	{"id": "toggle_autosprint", "label": "切换自动冲刺", "type": "key", "code": KEY_V},
	{"id": "reset_pos", "label": "回到出生点", "type": "key", "code": KEY_BACKSPACE},
]

# Active bindings: action_id -> {"type": "key"|"mouse"|"none", "code": int}
var bindings: Dictionary = {}

func _init() -> void:
	reset_defaults()

func reset_defaults() -> void:
	bindings.clear()
	for d in ACTION_DEFS:
		bindings[d["id"]] = {"type": d["type"], "code": int(d["code"])}

func set_binding(action_id: String, bind_type: String, code: int) -> void:
	swap_binding(action_id, bind_type, code)

func clear_binding(action_id: String) -> void:
	if bindings.has(action_id):
		bindings[action_id] = {"type": "none", "code": 0}

func is_unbound(action_id: String) -> bool:
	if not bindings.has(action_id):
		return true
	var b: Dictionary = bindings[action_id]
	return String(b.get("type", "none")) == "none" or int(b.get("code", 0)) == 0

static func valid_binding(kind: String, code: int) -> bool:
	if kind == "none":
		return code == 0
	if kind == "mouse":
		return code in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]
	if kind != "key" or code in [KEY_ESCAPE, KEY_TAB]:
		return false
	if code in [KEY_CTRL, KEY_ALT, KEY_SHIFT, KEY_META]:
		return true
	if code >= KEY_SPACE and code <= KEY_ASCIITILDE:
		return code < 97 or code > 122 # Physical letter keys use uppercase codes.
	if code < KEY_ESCAPE or code >= KEY_UNKNOWN:
		return false
	var label := OS.get_keycode_string(code)
	return not label.is_empty() and OS.find_keycode_from_string(label) == code

# Return the displaced action for the settings panel.
func swap_binding(action_id: String, kind: String, code: int) -> String:
	if not bindings.has(action_id) or not valid_binding(kind, code):
		return ""
	if kind == "none":
		bindings[action_id] = {"type": "none", "code": 0}
		return ""
	var displaced := ""
	for other: String in bindings:
		var entry: Dictionary = bindings[other]
		if other != action_id and entry.type == kind and entry.code == code:
			displaced = other
			break
	if not displaced.is_empty():
		bindings[displaced] = bindings[action_id]
	bindings[action_id] = {"type": kind, "code": code}
	return displaced

func from_dict(saved: Dictionary) -> void:
	reset_defaults()
	var overrides := {}
	for action: String in bindings:
		var entry: Variant = saved.get(action)
		if not (entry is Dictionary) or not (entry.get("type") is String):
			continue
		var kind := String(entry.get("type"))
		if kind == "none":
			overrides[action] = {"type": "none", "code": 0}
			continue
		var raw: Variant = entry.get("code")
		if not (raw is int or raw is float):
			continue
		if not is_finite(float(raw)) or raw <= 0 or raw >= KEY_UNKNOWN or raw != int(raw):
			continue
		if valid_binding(kind, int(raw)):
			overrides[action] = {"type": kind, "code": int(raw)}

	# Validate a snapshot, preserving swaps, cycles and unbound slots independent of JSON order.
	# Dropping an override may restore a default occupied by another override.
	while not overrides.is_empty():
		var owners := {}
		var conflict := false
		for action: String in bindings:
			var binding: Dictionary = overrides.get(action, bindings[action])
			if binding.type == "none":
				continue
			var token := "%s:%d" % [binding.type, binding.code]
			if owners.has(token):
				overrides.erase(owners[token])
				overrides.erase(action)
				conflict = true
				break
			owners[token] = action
		if not conflict:
			bindings.merge(overrides, true)
			break

func matches_event(action_id: String, event: InputEvent) -> bool:
	if not bindings.has(action_id):
		return false
	var b: Dictionary = bindings[action_id]
	if b["type"] == "none" or int(b["code"]) == 0:
		return false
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
	if b["type"] == "none" or int(b["code"]) == 0:
		return false
	if b["type"] == "key":
		return Input.is_physical_key_pressed(int(b["code"]))
	if b["type"] == "mouse":
		return Input.is_mouse_button_pressed(int(b["code"]))
	return false

func get_binding_label(action_id: String) -> String:
	if not bindings.has(action_id):
		return "?"
	var b: Dictionary = bindings[action_id]
	if b["type"] == "none" or int(b["code"]) == 0:
		return "未绑定"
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
		KEY_MINUS: return "-"
		KEY_EQUAL: return "="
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

func get_short_label(action_id: String) -> String:
	if is_unbound(action_id):
		return "—"
	return get_binding_label(action_id)

func save_all(config: ParkourConfig, loadouts: LoadoutManager = null) -> void:
	var data := {
		"bindings": bindings,
		"config": config.to_dict(),
	}
	if loadouts != null:
		data["loadouts"] = loadouts.to_dict()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func load_all(config: ParkourConfig, loadouts: LoadoutManager = null) -> void:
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
		from_dict(d["bindings"])
	if d.has("config") and d["config"] is Dictionary:
		config.from_dict(d["config"])
	if loadouts != null and d.has("loadouts") and d["loadouts"] is Dictionary:
		loadouts.from_dict(d["loadouts"])
