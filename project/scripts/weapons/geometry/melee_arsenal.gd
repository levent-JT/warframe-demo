extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const SILVER := Color(.68,.77,.87,.85)
const LACQUER := Color(.26,.009,.023,.58)
const JADE := Color(.018,.36,.275,.58)
const VIOLET := Color(.29,.065,.56,.58)

# The palm is at the origin. Profiles below are in millimetres along -Z.
static func _grip(m: C, end: float, accent: Color) -> void:
	P.tube(m, C.SUIT, 0, -89, end, 16.4, 15.)
	P.tube(m, C.GOLD, 0, end-6, end+6, 18.2)
	P.tube(m, C.ANODIZED, 0, end+6, end+19, 18., 13.)
	P.tube(m, accent, 0, end+18, end+21, 13.)
	P.tube(m, C.GOLD, 0, -92, -75, 18.5)
	if m.low: return
	var count := int((end+65)/22.)
	for j in count:
		var z := -64.+j*22.
		P.tube(m, accent, 0, z-7., z+7., 16.7)
		# Cross two curved bands on the surface, leaving diamond windows.
		for side: float in [-1.,1.]:
			for direction: float in [-1.,1.]:
				var prev := Vector3.ZERO
				for i in 9:
					var a := PI*i/8.
					var p := Vector3(side*.017*sin(a),.017*cos(a),(z+11.*direction*cos(a))*.001)
					if i>0: m._cyl(prev,p,.0036,.0036,C.BLACK,8,false,false)
					prev = p
		if j%3 == 0: P.disc(m, C.GOLD, 0, z, -18.,18.,2.6,8)

# Section = distance, centre height, half width, ridge thickness. Separate
# vertices along each bevel keep the edge highlight sharp through a swing.
static func _blade(m: C, sections: Array[Vector4], core: Color, single := false) -> void:
	var bands := [Vector2(0,1),Vector2(.74,.68),Vector2(1,.13),Vector2(.69,-.58),Vector2(0,-1)]
	var colors := [C.IRON if single else SILVER,core,C.EDGE,SILVER]
	for s: float in [-1.,1.]:
		for i in range(1,sections.size()):
			for j in 4:
				var start := m.v.size()
				for section: Vector4 in [sections[i-1],sections[i]]:
					for k in [j,j+1]:
						var p: Vector2 = bands[k]
						m.v.append(Vector3(p.x*section.w*s,section.y+p.y*section.z,-section.x)*.001)
						m.c.append(colors[j])
				var normal: Vector3 = (m.v[start+1]-m.v[start]).cross(m.v[start+2]-m.v[start]).normalized()*s
				for k in 4: m.n.append(normal)
				for k in ([0,2,1,1,2,3] if s>0 else [0,1,2,1,3,2]):
					m.idx.append(start+k)

static func katana(m: C) -> void:
	_grip(m,192,LACQUER)
	P.tube(m,C.BLACK,0,-105,-88,53.)
	P.tube(m,C.GOLD,0,-100,-94,54.)
	P.tube(m,C.GOLD,0,-135,-105,19.,17.)
	for i in 8:
		var r := Vector3(cos(i*PI/4.),sin(i*PI/4.),0.)
		m._cyl(r*.029+Vector3.FORWARD*.086,r*.029+Vector3.FORWARD*.107,.009,.008,C.GOLD,10)
		m._cyl(r*.029+Vector3.FORWARD*.085,r*.029+Vector3.FORWARD*.108,.006,.006,LACQUER,10)
	var sections: Array[Vector4] = []
	for i in 33:
		var t := i/32.
		sections.append(Vector4(128+839*t,54*t*t, (21.-4.*t)*(1.-.997*smoothstep(.925,1.,t)),5.8-5.75*pow(t,12.)))
	_blade(m,sections,C.IRON,true)
	for s: float in [-1.,1.]:
		for i in range(2,28):
			var p := sections[i]
			var q := sections[i+1]
			m._cyl(Vector3(p.w*s,p.y+3,-p.x)*.001,Vector3(q.w*s,q.y+3,-q.x)*.001,.0014,.0014,LACQUER,6,false,false)

static func greatsword(m: C) -> void:
	_grip(m,259,C.AMBER)
	P.tube(m,C.IRON,0,273,324,31.,9.)
	m._prism(Vector3(0,0,-.113),Vector3(.063,.27,.055),C.BLACK)
	for s: float in [-1.,1.]:
		m._prism(Vector3(0,.135*s,-.136),Vector3(.052,.125,.054),C.GOLD,Vector3(-.69*s,0,0))
		m._prism(Vector3(0,.151*s,-.161),Vector3(.054,.098,.038),C.ANODIZED,Vector3(-.69*s,0,0))
		m._prism(Vector3(.023*s,0,-.202),Vector3(.013,.106,.191),C.IRON)
		m._prism(Vector3(.031*s,0,-.21),Vector3(.009,.066,.066),C.GOLD,Vector3(PI/4,0,0))
		m._prism(Vector3(.036*s,0,-.21),Vector3(.006,.04,.04),C.SCARLET_PLATE,Vector3(PI/4,0,0))
		for j in 5:
			m._prism(Vector3(.018*s,0,-.36-j*.055),Vector3(.009,.112,.018),C.BLACK,Vector3(.52,0,0))
		m._rod(Vector3(.022*s,0,-.28),Vector3(.015*s,0,-1.18),.005,C.AMBER)
		for j in 4:
			var z := -.66-j*.105
			for y: float in [-1.,1.]:
				m._rod(Vector3(.019*s,0,z),Vector3(.017*s,.027*y,z+.043),.0028,C.GOLD)
		for y: float in [-1.,1.]:
			P.disc(m,C.GOLD,88*y,-113,29*s,35*s,12.,8)
			P.disc(m,C.SEAL,88*y,-113,35*s,36*s,6.,6)
	_blade(m,[Vector4(120,0,65,24),Vector4(310,0,96,22),Vector4(660,0,77,19),
		Vector4(1100,0,84,16),Vector4(1190,0,73,14),Vector4(1390,0,.1,.08)],C.ANODIZED)

static func spear(m: C) -> void:
	P.tube(m,C.ANODIZED,0,-1280,478,15.,13.)
	for z in [-1230,-956,-683,-445,-79,102,329,447]:
		P.tube(m,C.GOLD,0,z,z+10,17.)
		P.tube(m,JADE,0,z+10,z+30,16.)
	for z in [-400,-71]:
		P.tube(m,C.SUIT,0,z,z+153,16.)
		for j in 9: P.tube(m,C.IRON,0,z+j*17,z+j*17+5,16.8)
	P.tube(m,C.GOLD,0,475,511,22.,17.)
	P.tube(m,C.EDGE,0,511,596,17.,.3)
	P.tube(m,JADE,0,-1345,-1220,32.,16.)
	P.tube(m,C.GOLD,0,-1349,-1321,34.,32.)
	_blade(m,[Vector4(1330,0,18,19),Vector4(1400,0,57,16),
		Vector4(1490,0,46,13),Vector4(1720,0,.12,.08)],JADE)
	for s: float in [-1.,1.]:
		m._rod(Vector3(0,s*.025,-1.34),Vector3(0,s*.076,-1.42),.009,C.GOLD)
		m._cyl(Vector3(0,s*.076,-1.42),Vector3(0,s*.086,-1.5),.011,.0005,SILVER,10)
		m._rod(Vector3(s*.017,0,-1.4),Vector3(s*.013,0,-1.484),.004,C.GOLD)
		for j in 4:
			m._cyl(Vector3(.007*j,s*.018,-1.293),Vector3(.009*j,s*(.049+.008*j),-1.1+.012*j),.006,.0018,LACQUER,8)

static func whip(m: C) -> void:
	_grip(m,97,VIOLET)
	P.tube(m,C.IRON,0,-164,-85,27.,34.)
	for i in 5:
		P.tube(m,VIOLET,0,-160+i*14,-154+i*14,29.+i*1.5)
	P.tube(m,C.GOLD,0,-182,-163,21.,29.)
	P.tube(m,C.BLACK,0,-213,-182,12.,21.)
	for s: float in [-1.,1.]:
		m._rod(Vector3(0,s*.034,-.093),Vector3(0,s*.056,-.145),.009,C.GOLD)
		m._cyl(Vector3(0,s*.056,-.145),Vector3(0,s*.033,-.206),.01,.001,VIOLET,10)
