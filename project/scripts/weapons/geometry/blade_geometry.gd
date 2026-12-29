extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Sculpted shinogi-zukuri curved tactical katana pinned to (0, -0.094, -1.17).
static func build_into(mesh: Components) -> void:
	# Oval wrapped tsuka hilt (z = +0.17 to -0.13) with kashira & fuchi collars.
	mesh._cyl(Vector3(0,0,0.172),Vector3(0,0,0.154),0.015,0.016,Components.GOLD,12)
	mesh._cyl(Vector3(0,0,0.156),Vector3(0,0,0.168),0.012,0.011,Components.ANODIZED,10)
	mesh._loft(Vector3.ZERO,[
		Vector4(0.155,0.013,0.017,0.0),Vector4(0.020,0.0135,0.0185,0.0),
		Vector4(-0.125,0.014,0.019,0.0)],Components.ANODIZED,Vector3(PI/2,0,0),12,0.72)
	if not mesh.low:
		# Alternating diamond tsuka-ito cord wraps along the handle.
		for k in 11:
			var z := 0.138-float(k)*0.024
			mesh._prism(Vector3(0,0,z),Vector3(0.029,0.039,0.013),Components.SUIT,Vector3(0,0,0.18 if k%2==0 else -0.18),0.28)
			mesh._prism(Vector3(0,0.0195,z-0.011),Vector3(0.008,0.004,0.007),Components.GOLD,Vector3.ZERO,0.25)
	mesh._cyl(Vector3(0,0,-0.122),Vector3(0,0,-0.138),0.017,0.018,Components.GOLD,12)
	# Geometric octagonal machined tsuba guard at z = -0.144.
	mesh._prism(Vector3(0,0,-0.144),Vector3(0.068,0.088,0.008),Components.ANODIZED,Vector3.ZERO,0.34)
	mesh._prism(Vector3(0,0,-0.144),Vector3(0.074,0.094,0.005),Components.GOLD,Vector3.ZERO,0.34)
	if not mesh.low:
		for s: float in [-1.0,1.0]:
			mesh._prism(Vector3(0.021*s,0.022,-0.144),Vector3(0.009,0.014,0.010),Components.SEAL,Vector3.ZERO,0.22)
			mesh._prism(Vector3(0.021*s,-0.022,-0.144),Vector3(0.009,0.014,0.010),Components.SEAL,Vector3.ZERO,0.22)
	# Tapered machined brass habaki collar.
	mesh._prism(Vector3(0,-0.002,-0.165),Vector3(0.014,0.034,0.036),Components.GOLD,Vector3.ZERO,0.22)
	# True 6-vertex shinogi-zukuri curved katana blade sweeping cleanly to (0, -0.094, -1.17).
	const STATIONS := 14
	var start := mesh.v.size()
	for j in STATIONS:
		var t := float(j)/float(STATIONS-1)
		var z := lerpf(-0.176,-1.148,t)
		var drop := -0.091*pow(t,1.65)
		var tip_taper := 1.0-smoothstep(0.84,1.0,t)*0.72
		var half_w := lerpf(0.019,0.014,t)*tip_taper
		var spine_t := lerpf(0.0042,0.0026,t)*tip_taper
		var ridge_t := lerpf(0.0056,0.0034,t)*tip_taper
		var ridge_y := drop+half_w*0.24
		var top_y := drop+half_w
		var edge_y := drop-half_w
		# 6 cross-section stations around blade: mune spine -> right shinogi -> ha edge -> left shinogi.
		var ring_pts: Array[Vector3] = [
			Vector3(0.0,top_y,z),
			Vector3(spine_t,top_y-half_w*0.18,z),
			Vector3(ridge_t,ridge_y,z),
			Vector3(0.0,edge_y,z),
			Vector3(-ridge_t,ridge_y,z),
			Vector3(-spine_t,top_y-half_w*0.18,z)]
		var ring_nrm: Array[Vector3] = [
			Vector3(0,1,0),
			Vector3(0.82,0.57,0),
			Vector3(0.95,-0.31,0),
			Vector3(0,-1,0),
			Vector3(-0.95,-0.31,0),
			Vector3(-0.82,0.57,0)]
		var ring_col: Array[Color] = [Components.IRON,Components.IRON,Components.EDGE,Components.EDGE,Components.EDGE,Components.IRON]
		for i in 6:
			mesh.v.append(ring_pts[i])
			mesh.n.append(ring_nrm[i])
			mesh.c.append(ring_col[i])
		if j>0:
			for i in 6:
				var k := start+(j-1)*6+i
				var l := start+(j-1)*6+(i+1)%6
				mesh.idx.append_array(PackedInt32Array([k,k+6,l,l,k+6,l+6]))
	# Close the needle kissaki tip cleanly at exact (0, -0.094, -1.170).
	var tip_idx := mesh.v.size()
	mesh.v.append(Vector3(0.0,-0.094,-1.170))
	mesh.n.append(Vector3(0.0,-0.16,-0.987))
	mesh.c.append(Components.EDGE)
	var last_ring := start+(STATIONS-1)*6
	for i in 6:
		mesh.idx.append_array(PackedInt32Array([last_ring+i,tip_idx,last_ring+(i+1)%6]))
	# Razor-thin recessed fuller accent along upper spine (subtle, never bloated).
	if not mesh.low:
		for j in 8:
			var t0 := lerpf(0.06,0.78,float(j)/8.0)
			var t1 := lerpf(0.06,0.78,float(j+1)/8.0)
			var p0 := Vector3(0,-0.094*pow(t0,1.65)+0.0055,lerpf(-0.176,-1.170,t0))
			var p1 := Vector3(0,-0.094*pow(t1,1.65)+0.0055,lerpf(-0.176,-1.170,t1))
			mesh._cyl(p0,p1,0.0022,0.0022,Components.GLOW,6,false,false)
