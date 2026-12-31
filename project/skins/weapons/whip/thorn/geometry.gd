extends "res://scripts/weapons/geometry/melee_ornament.gd"

const AMETHYST := Color(.31,.038,.53,.73)
const LILAC := Color(.74,.44,1.,.8)

func generate() -> void:
	handle(97.,INK,AMETHYST)
	band(134.,101.,23.,AMETHYST,29.)
	band(184.,33.,14.,GILT,23.)
	band(195.,9.,17.,LIGHT)
	for s: float in [-1.,1.]:
		inlay([Vector2(-55,79*s),Vector2(76,69*s),Vector2(120,33*s),Vector2(38,45*s)],0.,13.,GILT,INK,.82)
		inlay([Vector2(16,104*s),Vector2(118,67*s),Vector2(152,11*s),Vector2(95,28*s)],0.,15.,LILAC,AMETHYST)
		inlay([Vector2(77,42*s),Vector2(142,62*s),Vector2(218,73*s),Vector2(157,36*s)],0.,14.,GILT,INK)
		inlay([Vector2(79,19*s),Vector2(105,52*s),Vector2(211,32*s),Vector2(148,13*s)],12.,22.,LILAC,AMETHYST)
		wire([Vector2(62,70*s),Vector2(101,47*s),Vector2(162,35*s)],23.,2.,LIGHT)
	inlay([Vector2(56,0),Vector2(116,50),Vector2(193,0),Vector2(116,-50)],23.,30.,GILT,INK)
	gem(119.,0.,49.,35.,31.,AMETHYST)
	gem(-105.,0.,25.,22.,17.,AMETHYST)

# The foundry caches this complete set. Each rig only animates transforms.
func commit_mesh(uv := PackedVector2Array(), tangents := PackedFloat32Array()) -> ArrayMesh:
	var grip := super.commit_mesh(uv,tangents)
	band(34.,76.,9.,INK)
	band(34.,48.,12.,AMETHYST,14.)
	band(8.,7.,15.,GILT)
	band(61.,4.,11.,LIGHT)
	for s: float in [-1.,1.]:
		inlay([Vector2(9,0),Vector2(32,16*s),Vector2(69,23*s),Vector2(42,6*s)],0.,9.,LILAC,AMETHYST)
	gem(30.,0.,20.,9.,13.,AMETHYST)
	var link := super.commit_mesh()
	band(8.,23.,22.,GILT,14.)
	bevel([Vector4(16,0,19,16),Vector4(54,0,32,16),Vector4(152,0,0,.1)],
			[Vector2(-1,0),Vector2(-.6,.55),Vector2(-.12,.94),Vector2(.12,.94),Vector2(.6,.55),Vector2(1,0)],
			[LILAC,AMETHYST,LIGHT,AMETHYST,LILAC])
	for s: float in [-1.,1.]:
		inlay([Vector2(-25,50*s),Vector2(49,32*s),Vector2(77,8*s),Vector2(29,13*s)],0.,8.,GILT,AMETHYST)
	gem(39.,0.,28.,17.,17.,AMETHYST)
	grip.set_meta(&"whip_parts",[link,super.commit_mesh()])
	return grip
