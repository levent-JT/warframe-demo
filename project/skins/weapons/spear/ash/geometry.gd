extends "res://scripts/weapons/geometry/melee_forge.gd"

func generate() -> void:
	band(385.,1800.,16.6,ASH,15.)
	# Steel shoe and socket. Both are pinned through the wooden shaft.
	band(-538.,44.,18.,BLUED,15.5)
	band(-578.,36.,15.5,SATIN,.35)
	band(-489.,56.,16.7,BLUED,18.)
	band(-464.,7.,17.6,SATIN)
	pin(-490.,0.,17.,3.6,OXIDE)
	for z: float in [-92.,232.]:
		band(z+89.,178.,16.9,HIDE)
		spiral(z,z+178.,16.95,14,HIDE)
		for d: float in [0.,170.]: binding(z+d,5,18.,CORD)
	# Narrow forged langets with domed rivets protect the haft.
	for s: float in [-1.,1.]:
		_prism(Vector3(.015*s,0,-1.196),Vector3(.0055,.018,.279),BLUED)
		_prism(Vector3(0,.015*s,-1.239),Vector3(.016,.0055,.197),BLUED)
	for z: float in [1077.,1142.,1207.]:
		pin(z,0.,18.2,4.1,SATIN)
	binding(1049.,9,17.8,CORD)
	band(1320.,179.,11.8,BLUED,20.5)
	for z: float in [1236.,1251.,1360.,1394.]:
		var r := 22.1-.049*(z-1236.)
		band(z,6.,r,SATIN)
		band(z+4.,1.6,r,OXIDE)
	pin(1283.,0.,18.6,4.3,SATIN)
	for s: float in [-1.,1.]:
		inlay([Vector2(1314,10*s),Vector2(1356,71*s),Vector2(1367,69*s),Vector2(1354,9*s)],2.6,7.8,SATIN,BLUED,.79)
	bevel([Vector4(1392,0,9,12),Vector4(1418,0,22,10),Vector4(1468,0,37,9),
			Vector4(1510,0,36,8),Vector4(1602,0,23,6),Vector4(1693,0,6,2.7),Vector4(1720,0,0,0)],
			[Vector2(-1,0),Vector2(-.91,.14),Vector2(-.34,.48),Vector2(-.11,.96),Vector2(0,1),
			Vector2(.11,.96),Vector2(.34,.48),Vector2(.91,.14),Vector2(1,0)],
			[POLISH,SATIN,BLUED,SATIN,SATIN,BLUED,SATIN,POLISH])
