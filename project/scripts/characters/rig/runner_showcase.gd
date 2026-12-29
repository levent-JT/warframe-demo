extends RefCounted

const Wardrobe = preload("res://scripts/characters/playable_avatar.gd")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const NO_STANCE := {}
# Rest pose only, in the local facing frame. The menu always uses the
# same two-hand solver and the same garment rig as play.
const STANCES := {
	"nahida":{"hip":Vector3(.024,-.005,.006),"toe":Vector2(.106,.118),"roll":-.064,"tilt":.074,"yaw":-.046,
		"aim":Vector3(-.42,.74,-.13),"butt":Vector3(.028,-.078,-.112)},
	"aha":{"hip":Vector3(-.036,-.007,.008),"toe":Vector2(.148,.134),"roll":.084,"tilt":-.082,"yaw":.058,
		"aim":Vector3(-.47,.88,-.12),"butt":Vector3(.052,-.096,-.148)},
	"firefly":{"hip":Vector3(-.030,-.006,.004),"toe":Vector2(.124,.120),"roll":.068,"tilt":-.064,"yaw":.048,
		"aim":Vector3(-.46,.82,-.13),"butt":Vector3(.042,-.090,-.142)},
	"kafka":{"hip":Vector3(.036,-.008,.006),"toe":Vector2(.160,.118),"roll":-.076,"tilt":.068,"yaw":-.052,
		"aim":Vector3(-.38,.92,-.06),"butt":Vector3(.056,-.100,-.136)},
	"acheron":{"hip":Vector3(-.034,-.008,.005),"toe":Vector2(.166,.128),"roll":.070,"tilt":-.052,"yaw":.056,
		"aim":Vector3(-.34,.96,-.04),"butt":Vector3(.058,-.094,-.148)},
	"furina":{"hip":Vector3(.034,-.007,.009),"toe":Vector2(.118,.116),"roll":-.082,"tilt":.084,"yaw":-.044,
		"aim":Vector3(-.50,.76,-.15),"butt":Vector3(.038,-.112,-.134)},
	"raiden":{"hip":Vector3(-.028,-.006,.004),"toe":Vector2(.144,.124),"roll":.062,"tilt":-.046,"yaw":.042,
		"aim":Vector3(-.42,.88,-.10),"butt":Vector3(.048,-.098,-.144)},
	"hutao":{"hip":Vector3(.036,-.006,.010),"toe":Vector2(.114,.126),"roll":-.088,"tilt":.086,"yaw":-.050,
		"aim":Vector3(-.52,.78,-.16),"butt":Vector3(.036,-.104,-.138)},
}

static func fill(parent: Node3D,at: Vector3,color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_cull_mask = 4
	light.light_color = color
	light.position = at
	light.omni_range = 4.0
	light.visible = false
	parent.add_child(light)
	return light

@warning_ignore("unused_parameter")
static func gesture(costume: Wardrobe, preview: bool, hero: String) -> float:
	if costume:
		costume.listen = 0.
	return 0.0

static func head_angles(costume: Wardrobe, clock: float, shift: float, _breath: float,
		_bow: float, stance: Dictionary, heading: float, tilt: float) -> Vector3:
	var gaze_clock := costume.cloth.age if costume else clock
	var glance := Pose.pulse(fmod(gaze_clock,8.3),3.1,3.65,4.91)
	var head_pitch := 0.038+_breath*0.019-glance*0.042
	heading += 0.126*glance+0.015*shift
	tilt += 0.038*shift
	head_pitch -= .29*_bow
	tilt -= .067*_bow
	if costume:
		tilt += .116*costume.listen
		heading -= .106*costume.listen
		head_pitch -= .076*costume.listen
	if stance:
		tilt += stance.tilt
		heading += stance.yaw
	return Vector3(head_pitch,heading,tilt)

static func light_pose(node: Node3D,key: OmniLight3D,rim: OmniLight3D) -> void:
	key.position = node.basis.inverse()*Vector3(-1.45,2.58,1.4)
	key.light_energy = 6.5
	rim.position = node.basis.inverse()*Vector3(1.28,1.89,-1.01)
	rim.light_energy = 8.1
