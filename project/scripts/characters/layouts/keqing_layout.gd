extends RefCounted

@warning_ignore("unused_parameter")
static func populate(layout, id: String) -> void:
	# Decoupled Keqing Cloth Rig (148 joints):
	# - 4 layered XPBD twintail strands (TailL0/L1, TailR0/R1) for lush fanned violet hair
	# - 16x4 periodic PBD pleated skirt (Panel_00_0..Panel_15_3) matching exact Keqing17 radii
	# - Independent 3x5 open 2D XPBD lotus-cloak sheet (Cloak) eliminating center x=0 tear
	# - Independent 5-link twin trailing waist ribbons (Ribbon0/1) with zero cross-bleed
	var tail_in := [
		Vector3(0.062,1.440,-0.055),Vector3(0.088,1.320,-0.108),Vector3(0.112,1.200,-0.145),
		Vector3(0.122,1.080,-0.175),Vector3(0.115,0.960,-0.175),Vector3(0.132,0.860,-0.180)
	]
	var tail_out := [
		Vector3(0.094,1.440,-0.058),Vector3(0.120,1.320,-0.116),Vector3(0.168,1.200,-0.155),
		Vector3(0.180,1.080,-0.185),Vector3(0.156,0.960,-0.180),Vector3(0.152,0.860,-0.184)
	]
	# Register TailL0 first (chains[0]) so verify_avatars gust() exercises live XPBD hair!
	layout._chain("TailL0",layout.HAIR,2,-1.0,tail_in,[],0.92)
	layout._chain("TailL1",layout.HAIR,2,-1.0,tail_out,[],1.15)
	layout._chain("TailR0",layout.HAIR,2,1.0,tail_in,[],0.92)
	layout._chain("TailR1",layout.HAIR,2,1.0,tail_out,[],1.15)
	for i in 2:
		var s := i*2.0-1.0
		var k := str(i)
		layout._chain("Bang"+k,layout.FRINGE,2,s,[Vector3(0.098,1.366,0.062),Vector3(0.100,1.305,0.066)])
		layout._chain("Front"+k,layout.HEM,0,s,[Vector3(0.080,0.902,0.122),Vector3(0.103,0.810,0.161)])
		layout._chain("Back"+k,layout.HEM,0,s,[Vector3(0.080,0.902,-0.065),Vector3(0.103,0.810,-0.106)])
	layout.panel_top = 0.968
	layout.panel_bottom = 0.680
	layout.panel_center_z = 0.032
	layout.grid = layout.names.size()
	for j in layout.ROWS:
		var f: float = j/(layout.ROWS-1.0)
		var y := lerpf(layout.panel_top,layout.panel_bottom,f)
		var flare := pow(f,0.78)
		for i in layout.COLUMNS:
			var a: float = i*TAU/layout.COLUMNS
			var rear := smoothstep(-0.10,-0.85,cos(a))
			var r_fs := 0.118+0.095*flare
			var r_bk := 0.104+0.086*flare
			var r := lerpf(r_fs,r_bk,rear)
			layout.names.append("Panel_%02d_%d"%[i,j])
			layout.pivots.append(Vector3(r*sin(a),y,layout.panel_center_z+r*cos(a)))
	# Independent 3x5 Open 2D XPBD Lotus-Cloak Sheet (cols ordered -X -> +X for outward normal!)
	var cloak_pts := [
		Vector3(-0.135,1.045,-0.100),Vector3(0.0,1.030,-0.105),Vector3(0.135,1.045,-0.100),
		Vector3(-0.105,0.980,-0.175),Vector3(0.0,0.970,-0.180),Vector3(0.105,0.980,-0.175),
		Vector3(-0.088,0.915,-0.255),Vector3(0.0,0.910,-0.255),Vector3(0.088,0.915,-0.255),
		Vector3(-0.108,0.850,-0.340),Vector3(0.0,0.855,-0.330),Vector3(0.108,0.850,-0.340),
		Vector3(-0.125,0.790,-0.425),Vector3(0.0,0.805,-0.395),Vector3(0.125,0.790,-0.425)
	]
	layout._xpbd_sheet("Cloak",layout.MANTLE,1,[1,1,1],3,5,cloak_pts,1.18)
	# Twin Independent 5-link XPBD Waist Ribbons (zero cross-bleed across x=0!)
	var rib_l := [
		Vector3(0.048,1.030,-0.015),Vector3(0.062,0.940,-0.068),Vector3(0.084,0.850,-0.125),
		Vector3(0.108,0.760,-0.158),Vector3(0.106,0.675,-0.185)
	]
	var rib_r := []
	for p: Vector3 in rib_l: rib_r.append(Vector3(-p.x,p.y,p.z))
	layout._xpbd_strand("Ribbon0",layout.SASH,1,1,-1.0,rib_l,1.22)
	layout._xpbd_strand("Ribbon1",layout.SASH,1,1,1.0,rib_r,1.22)
