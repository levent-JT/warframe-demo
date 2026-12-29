extends RefCounted

const DEFAULT_LANCE := "m200_phantom"
const LANCE_SKINS: Array[String] = ["m200_phantom", "classic"]
const LANCE_SKIN_NAMES := {
	"m200_phantom": "CF M200-幻影",
	"classic": "极光·经典",
}

# Delta Force (三角洲行动) popular 1x optics for Rifles & SMGs
const DEFAULT_OPTIC_1X := "panoramic"
const OPTICS_1X: Array[String] = ["panoramic", "holo2", "osight", "cobra"]
const OPTIC_1X_NAMES := {
	"panoramic": "全景红点",
	"holo2": "全息二型",
	"osight": "Osight 微型",
	"cobra": "Cobra 准直",
}
const OPTIC_1X_WEAPONS: Array[String] = ["carbine", "smg", "warden", "triad", "kite"]

static func validate_lance(value: Variant) -> String:
	if value is String and value in LANCE_SKINS: return value
	return DEFAULT_LANCE

static func validate_optic_1x(value: Variant) -> String:
	if value is String and value in OPTICS_1X: return value
	return DEFAULT_OPTIC_1X

static func uses_optic_1x(gun_id: String) -> bool:
	return gun_id in OPTIC_1X_WEAPONS

static func optic_1x_index(optic_id: String) -> int:
	var idx := OPTICS_1X.find(optic_id)
	return idx if idx >= 0 else 0
