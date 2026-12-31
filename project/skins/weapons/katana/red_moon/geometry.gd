extends "res://scripts/weapons/geometry/melee_ornament.gd"

func generate() -> void:
	handle(190.,INK,BLOOD)
	tassel(-210.,0.,94.,BLOOD,93.)
	band(93.,15.,28.,BRONZE)
	# Pierced wheel guard, crossed by feathered quillons.
	for i in 36:
		var a := TAU*i/36.
		var b := TAU*(i+1)/36.
		for r: float in [.047,.056]:
			var u := Vector3(r*sin(a),r*cos(a),-.093)
			var w := Vector3(r*sin(b),r*cos(b),-.093)
			_cyl(u,w,.0034,.0034,GILT if r>.05 else INK,10,false,false)
		if i%6 == 0:
			_cyl(Vector3(0,0,-.093),Vector3(.056*sin(a),.056*cos(a),-.093),.006,.003,GILT)
	for s: float in [-1.,1.]:
		for j in 3:
			var z := 91.+s*(j*14.-12.)
			var y := s*(81.-12.*j)
			inlay([Vector2(89,15*s),Vector2(z-9,y*.66),Vector2(z+23*s,y),Vector2(z+8,y*.55)],5.,14.-j, GILT,INK)
		gem(94.,s*36.,12.,18.,15.,BLOOD)
	var sections: Array[Vector4] = []
	for i in 84:
		var t := i/83.
		var tip := pow(maxf(0.,(t-.91)/.09),1.55)
		var y := 33.*t*t+21.*tip
		sections.append(Vector4(103.+864.*t,y,(24.-4.*t)*(1.-tip),6.5-6.4*tip))
	bevel(sections,[Vector2(-1,0),Vector2(-.89,.29),Vector2(-.56,.74),Vector2(-.49,.78),
			Vector2(.35,1),Vector2(.75,.86),Vector2(.86,.82),Vector2(.98,.52),Vector2(1,0)],
			[SILVER,BLOOD,LIGHT,INK,Color(.066,.022,.04,.82),GILT,BLOOD,PALE])
	var line := PackedVector2Array()
	for p in sections:
		if p.z < 16.: break
		line.append(Vector2(p.x,p.y+p.z*(-.35+.12*sin(p.x*.082)+.07*sin(p.x*.17))))
	wire(line,5.7,1.25,BLOOD)
	inlay([Vector2(100,-24),Vector2(171,-17),Vector2(212,18),Vector2(100,25)],5.,10.,GILT,INK,.88)
	gem(143.,0.,36.,15.,11.,BLOOD)
	for j in 6:
		var z := 187.+21.*j
		wire([Vector2(z,12),Vector2(z+14,3),Vector2(z+10,-4)],6.9,1.3,PALE if j%3==0 else BRONZE)
