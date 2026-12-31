extends "res://scripts/weapons/geometry/melee_ornament.gd"

const BLUE := Color(.018,.12,.32,.78)
const ICE := Color(.24,.69,.97,.82)

func generate() -> void:
	handle(260.,INK,ICE)
	gem(-270.,0.,35.,24.,17.,BLUE)
	var sections: Array[Vector4] = [
		Vector4(80,0,41,25),Vector4(208,0,89,24),Vector4(345,0,71,20),
		Vector4(449,0,80,18),Vector4(1010,0,65,15),Vector4(1170,0,59,12),
		Vector4(1320,0,27,7),Vector4(1390,0,0,.1)]
	bevel(sections,[Vector2(-1,0),Vector2(-.93,.28),Vector2(-.66,.68),Vector2(-.56,.73),
			Vector2(-.48,.59),Vector2(-.11,.75),Vector2(0,1),Vector2(.11,.75),Vector2(.48,.59),
			Vector2(.56,.73),Vector2(.66,.68),Vector2(.93,.28),Vector2(1,0)],
			[SILVER,ICE,BLUE,SILVER,INK,LIGHT,LIGHT,INK,SILVER,BLUE,ICE,SILVER])
	for s: float in [-1.,1.]:
		inlay([Vector2(90,12*s),Vector2(34,146*s),Vector2(74,114*s),Vector2(149,53*s)],0.,21.,STEEL,BLUE)
		inlay([Vector2(93,7*s),Vector2(99,91*s),Vector2(255,211*s),Vector2(192,86*s)],0.,26.,GILT,INK,.86)
		inlay([Vector2(114,59*s),Vector2(120,103*s),Vector2(244,199*s),Vector2(182,92*s)],19.,30.,SILVER,BLUE)
		wire([Vector2(129,79*s),Vector2(155,113*s),Vector2(205,157*s)],30.,3.,LIGHT)
		inlay([Vector2(145,53*s),Vector2(251,121*s),Vector2(368,144*s),Vector2(257,79*s)],0.,16.,SILVER,ICE)
		inlay([Vector2(175,49*s),Vector2(289,94*s),Vector2(493,103*s),Vector2(343,62*s)],0.,17.,STEEL,BLUE)
		wire([Vector2(236,64*s),Vector2(326,84*s),Vector2(446,96*s)],18.,2.5,GILT)
		inlay([Vector2(116,0),Vector2(203,79*s),Vector2(526,0),Vector2(244,22*s)],16.,24.,GILT,BLUE,.87)
		wire([Vector2(465,0),Vector2(565,21*s),Vector2(740,0)],17.,2.,GILT)
	inlay([Vector2(51,0),Vector2(168,88),Vector2(344,0),Vector2(168,-88)],24.,35.,SILVER,INK)
	gem(168.,0.,87.,65.,36.,ICE)
	gem(365.,0.,53.,18.,25.,BLUE)
	gem(565.,0.,44.,14.,19.,BLUE)
