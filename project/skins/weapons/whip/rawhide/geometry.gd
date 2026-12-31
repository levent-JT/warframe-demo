extends "res://scripts/weapons/geometry/melee_forge.gd"

func generate() -> void:
	# Short plaited handle with two raised knots and a flat wrist thong.
	band(34.,304.,13.8,PLAIT,16.4)
	for z: float in [-99.,139.]:
		var radius := 20.8 if z<0. else 18.
		turned([Vector4(z-19,radius*.78,radius*.78,0),Vector4(z-12,radius,radius,0),
				Vector4(z+12,radius,radius,0),Vector4(z+19,radius*.78,radius*.78,0)],PLAIT)
		for side: float in [-1.,1.]:
			for j in 3:
				var path := PackedVector2Array()
				for k in 81:
					var a := k/80.*TAU
					path.append(Vector2(a,z+side*7.*sin(a*4.+TAU*j/3.)))
				strip(radius,radius,path,4.,.89,HIDE)
		for d: float in [-23.,18.]: binding(z+d,3,radius*.808,CORD)
	pin(-116.,0.,16.,3.3,TARNISH)
	var loop := PackedVector3Array()
	for k in 61:
		var a := k*TAU/60.
		var u := 1.-cos(a)
		loop.append(Vector3(8.*sin(a*1.5),27.*sin(a)-36.*u,114.+85.*u))
	cord_path(loop,3.45,HIDE,12)
	band(180.,45.,10.5,PLAIT,14.)
	binding(185.,8,12.3,CORD)

func commit_mesh(uv := PackedVector2Array(), tangents := PackedFloat32Array()) -> ArrayMesh:
	var grip := super.commit_mesh(uv,tangents)
	# Small overlaps hide joint seams when the lash doubles back on itself.
	band(11.5,24.8,10.37,PLAIT,10.45)
	var link := super.commit_mesh()
	band(6.,18.,4.3,HIDE)
	binding(1.,6,4.8,CORD)
	band(50.,77.,2.2,HIDE,3.6)
	band(91.,12.,2.8,CORD)
	for j in 5:
		var a := j*TAU/5.
		_cyl(Vector3(0,0,-.094),Vector3(.005*sin(a),.006*cos(a),-.152+.003*j),.00095,.00024,CORD,8)
	grip.set_meta(&"whip_parts",[link,super.commit_mesh()])
	grip.set_meta(&"whip_tip_scale",.34)
	grip.set_meta(&"whip_subdivisions",3)
	return grip
