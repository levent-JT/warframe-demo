extends "res://scripts/weapons/geometry/melee_forge.gd"

func generate() -> void:
	# Slight waist to the ray-skin grip, dark silk crossing over each face.
	var ray := Color(.275,.221,.15,.16)
	turned([Vector4(-201,11,16,1),Vector4(-80,10,15.1,0),Vector4(78,11,17,0)],CORD)
	for j in 11:
		var z := -171.+j*22.
		inlay([Vector2(z-7,0),Vector2(z,10),Vector2(z+7,0),Vector2(z,-10)],9.6,11.1,ray,ray)
	for j in 12:
		var z := -182.+j*22.
		for side: float in [0.,PI]:
			for direction: float in [-1.,1.]:
				var path := PackedVector2Array()
				for k in 21:
					var a := PI*(float(k)/20.-.5)
					path.append(Vector2(a+side,z+direction*11.*sin(a)))
				var over := .45*direction*(1. if j%2 else -1.)
				strip(11.2+over,17.1,path,11.3,1.45,CORD)
	for z: float in [-138.,16.]:
		pin(z,0.,12.9,2.55,TARNISH)
	turned([Vector4(-211,6,11,1),Vector4(-208,12,17,1),Vector4(-204,13,18,1),Vector4(-193,13,18,1)],OXIDE)
	turned([Vector4(70,13,18,0),Vector4(83,13.3,19,0)],OXIDE)
	for z: float in [-194.,82.]:
		turned([Vector4(z,13.35,18.5,0),Vector4(z+1.3,13.35,18.5,0)],TARNISH)
	# Pierced iron tsuba. The open rim and spokes are separate forged sections.
	turned([Vector4(85,21,28,0),Vector4(91,21,28,0)],OXIDE)
	for i in 8:
		var a := TAU*i/8.
		_prism(Vector3(.026*cos(a),.027*sin(a),-.088),Vector3(.024,.008,.0058),OXIDE,Vector3(0,0,a))
	var ring := PackedVector3Array()
	for i in 81:
		var a := TAU*i/80.
		ring.append(Vector3(37*cos(a),40*sin(a),-88))
	cord_path(ring,3.65,OXIDE,16)
	for z: float in [83.,91.]:
		turned([Vector4(z,14,20,0),Vector4(z+2.,14,20,0)],BRASS)
	turned([Vector4(93,7.8,18,0),Vector4(97,7.8,18,0),Vector4(121,5.3,16.8,0)],BRASS,.39)
	turned([Vector4(98,7.84,18,0),Vector4(99,7.84,18,0)],TARNISH,.39)
	# Shallow sori, a longitudinal bo-hi, and a separate polished tip.
	var sections: Array[Vector4] = []
	for i in 64:
		var t := i/63.
		var tip := pow(maxf(0.,(t-.925)/.075),1.67)
		sections.append(Vector4(115.+852.*t,41.*t*t+13.*tip,(16.6-3.6*t)*(1.-tip),(4.8-1.7*t)*(1.-tip)))
	bevel(sections,[Vector2(-1,0),Vector2(-.94,.17),Vector2(-.67,.49),Vector2(.29,1),
			Vector2(.43,.91),Vector2(.49,.68),Vector2(.68,.67),Vector2(.77,.92),Vector2(.9,.85),Vector2(1,0)],
			[POLISH,Color(.56,.575,.58,.77),SATIN,POLISH,BLUED,Color(.23,.25,.27,.84),SATIN,POLISH,BLUED])
