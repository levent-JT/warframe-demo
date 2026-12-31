extends "res://scripts/weapons/geometry/melee_ornament.gd"

const JADE := Color(.017,.46,.31,.72)
const PINE := Color(.008,.084,.069,.58)

func generate() -> void:
	band(340.,1720.,16.,PINE)
	for z: float in [-432.,-187.,109.,502.,818.,1111.]:
		band(z,85.,17.,JADE)
		for s: float in [-1.,1.]:
			band(z+s*44.,12.,19.,GILT)
			band(z+s*36.,4.,18.,INK)
			band(z+s*52.,4.,17.,PALE)
		gem(z,0.,30.,10.,16.,PINE)
	for z: float in [-44.,295.,660.,965.]:
		for j in 16:
			band(z-80.+10.*j,8.,16.8,INK if z<400. else PINE)
	for j in 2:
		var prev := Vector3.ZERO
		for k in 121:
			var a := k*TAU/30.+PI*j
			var p := Vector3(.017*sin(a),.017*cos(a),-.525-.005*k)
			if k: _cyl(prev,p,.0018,.0018,GILT,8,false,false)
			prev = p
	band(-544.,104.,23.,GILT,.1)
	band(-501.,34.,21.,JADE,25.)
	band(1205.,126.,29.,BRONZE,18.)
	band(1176.,45.,26.,JADE,22.)
	tassel(1202.,-22.,314.,BLOOD,125.)
	tassel(1202.,-16.,225.,BLOOD,156.)
	bevel([Vector4(1242,0,23,17),Vector4(1350,0,54,16),Vector4(1428,0,39,14),
			Vector4(1585,0,31,10),Vector4(1720,0,0,.1)],
			[Vector2(-1,0),Vector2(-.88,.32),Vector2(-.51,.7),Vector2(-.17,.96),Vector2(0,.84),
			Vector2(.17,.96),Vector2(.51,.7),Vector2(.88,.32),Vector2(1,0)],
			[PALE,JADE,PINE,LIGHT,LIGHT,PINE,JADE,PALE])
	# A horned dragon wraps the socket. Swept whiskers frame the leaf blade.
	for s: float in [-1.,1.]:
		inlay([Vector2(1126,98*s),Vector2(1214,77*s),Vector2(1286,26*s),Vector2(1204,51*s)],0.,14.,GILT,PINE)
		inlay([Vector2(1212,16*s),Vector2(1328,88*s),Vector2(1451,107*s),Vector2(1337,60*s)],0.,14.,GILT,JADE)
		wire([Vector2(1267,42*s),Vector2(1324,79*s),Vector2(1416,99*s)],14.,1.9,PALE)
		for j in 3:
			var z := 1215.+j*34.
			inlay([Vector2(z-62,43*s),Vector2(z+4,38*s),Vector2(z+37,0),Vector2(z-6,0)],15.,26.+j,GILT,PINE)
		inlay([Vector2(1252,49*s),Vector2(1325,42*s),Vector2(1411,0),Vector2(1312,4*s)],22.,32.,GILT,JADE)
		gem(1312.,21.*s,24.,10.,33.,PINE)
		wire([Vector2(1374,8*s),Vector2(1415,53*s),Vector2(1467,65*s),Vector2(1508,57*s)],21.,2.8,GILT)
	gem(1224.,0.,31.,22.,29.,JADE)
