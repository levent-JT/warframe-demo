extends RefCounted

# Metres in the upright combat pose. Mesh bounds, accessories and skin
# variants never determine the hit volumes or the movement capsule.
const CHILD := "child"
const YOUTH := "youth"
const ADULT := "adult"

const BY_HERO := {
	"nahida": CHILD,
	"keqing": YOUTH, "hutao": YOUTH, "furina": YOUTH, "firefly": YOUTH, "aha": YOUTH,
	"raiden": ADULT, "kafka": ADULT, "acheron": ADULT,
	"runner": ADULT,
}

const SHAPES := {
	CHILD: {
		"height": 1.45, "head_radius": 0.15, "head_y": 1.30,
		"body_radius": 0.14, "body_height": 0.50, "body_y": 0.90,
		"hip_y": 0.77, "leg_radius": 0.070, "leg_height": 0.84, "stance_spread": 0.075,
	},
	YOUTH: {
		"height": 1.65, "head_radius": 0.13, "head_y": 1.52,
		"body_radius": 0.17, "body_height": 0.61, "body_y": 1.085,
		"hip_y": 0.93, "leg_radius": 0.085, "leg_height": 1.015, "stance_spread": 0.09,
	},
	ADULT: {
		"height": 1.80, "head_radius": 0.11, "head_y": 1.69,
		"body_radius": 0.20, "body_height": 0.72, "body_y": 1.22,
		"hip_y": 1.04, "leg_radius": 0.10, "leg_height": 1.14, "stance_spread": 0.10,
	},
}

static func for_hero(id: String) -> Dictionary:
	return SHAPES[BY_HERO.get(id, YOUTH)]
