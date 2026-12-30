extends RefCounted

# Single Source of Truth for playable hero roster metadata:
# Display names, faction titles, accent colors, and showcase camera framing profiles.

const Layout = preload("res://scripts/characters/avatar_layout.gd")
const OfficialLayout = preload("res://scripts/characters/layouts/official_layout.gd")

const NAMES := {
	"keqing": "刻晴", "nahida": "纳西妲", "furina": "芙宁娜",
	"raiden": "雷电将军", "hutao": "胡桃", "aha": "阿哈",
	"firefly": "流萤", "kafka": "卡芙卡", "acheron": "黄泉",
}
const CUSTOM := {}

const TITLES := {
	"keqing": "原神 · 刻晴",
	"nahida": "原神 · 纳西妲",
	"furina": "原神 · 芙宁娜",
	"raiden": "原神 · 雷电将军",
	"hutao": "原神 · 胡桃",
	"aha": "欢愉 · 阿哈",
	"firefly": "星穹铁道 · 流萤",
	"kafka": "星穹铁道 · 卡芙卡",
	"acheron": "星穹铁道 · 黄泉",
}

const ACCENT := {
	"keqing": Color("bd97ed"), "nahida": Color("b0de61"), "furina": Color("58b4ff"),
	"raiden": Color("9f74ff"), "hutao": Color("ff5a52"), "aha": Color("ff3858"),
	"firefly": Color("6be8cf"), "kafka": Color("d65a96"), "acheron": Color("8e6cff"),
}

const SHOWCASE_OVERRIDES := {
	"nahida": {"small": true, "depth": 2.74, "body_focus": 0.765, "head_focus": 1.298},
	"aha": {"small": false, "depth": 3.02, "body_focus": 0.882, "head_focus": 1.540},
	"keqing": {"small": false, "depth": 3.02, "body_focus": 0.882, "head_focus": 1.524},
}

static func source(id: String) -> String:
	return id

static func display_title(id: String) -> String:
	return String(TITLES.get(id, NAMES.get(id, id)))

static var _framing: Dictionary = {}

static func showcase_profile(id: String) -> Dictionary:
	if _framing.has(id):
		return _framing[id]
	var framing := _base_framing(id).duplicate()
	var fit := float(Layout.MODEL_FIT.get(id, 1.0))
	for key in ["depth", "body_focus", "head_focus"]:
		framing[key] *= fit
	_framing[id] = framing
	return framing

static func _base_framing(id: String) -> Dictionary:
	if SHOWCASE_OVERRIDES.has(id):
		return SHOWCASE_OVERRIDES[id]
	if OfficialLayout.has_profile(id):
		var prof: Dictionary = OfficialLayout.get_profile(id)
		return {
			"small": false,
			"depth": 3.02,
			"body_focus": 0.882,
			"head_focus": float(prof.get("head_focus", 1.524)),
		}
	return SHOWCASE_OVERRIDES["keqing"]
