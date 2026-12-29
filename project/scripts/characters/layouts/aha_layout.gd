extends RefCounted

@warning_ignore("unused_parameter")
static func populate(layout, id: String) -> void:
	# 6 independent layered XPBD back hair strands (Inner/Mid/Outer per side, subtle drag cascade)
	var hair_in := [Vector3(0.035,1.460,-0.056),Vector3(0.060,1.260,-0.133),Vector3(0.110,1.060,-0.231),
		Vector3(0.195,0.860,-0.354),Vector3(0.225,0.640,-0.474),Vector3(0.265,0.400,-0.515)]
	var hair_mid := [Vector3(0.085,1.460,-0.025),Vector3(0.125,1.260,-0.095),Vector3(0.185,1.060,-0.225),
		Vector3(0.310,0.860,-0.345),Vector3(0.360,0.640,-0.462),Vector3(0.445,0.400,-0.500)]
	var hair_out := [Vector3(0.115,1.460,-0.018),Vector3(0.180,1.260,-0.095),Vector3(0.265,1.060,-0.207),
		Vector3(0.415,0.860,-0.305),Vector3(0.495,0.640,-0.435),Vector3(0.585,0.400,-0.518)]
	# Register HairL0 first (chains[0]) with legacy Tail0/Tail1 layout.bindings for initial GLB import
	layout._chain("HairL0",layout.HAIR,2,-1.0,hair_in,["Tail0_0","Tail0_1","Tail0_2","Tail0_3","Tail0_4","Tail0_5"],0.92)
	layout._chain("HairL1",layout.HAIR,2,-1.0,hair_mid,[],1.06)
	layout._chain("HairL2",layout.HAIR,2,-1.0,hair_out,[],1.22)
	layout._chain("HairR0",layout.HAIR,2,1.0,hair_in,["Tail1_0","Tail1_1","Tail1_2","Tail1_3","Tail1_4","Tail1_5"],0.92)
	layout._chain("HairR1",layout.HAIR,2,1.0,hair_mid,[],1.06)
	layout._chain("HairR2",layout.HAIR,2,1.0,hair_out,[],1.22)
	for i in 2:
		var s := i*2.0-1.0 # 0 -> -1 (left +X via -side in layout._chain), 1 -> +1 (right -X)
		var k := str(i)
		layout._chain("Bang"+k,layout.FRINGE,2,s,[
			Vector3(0.075,1.460,0.065),Vector3(0.085,1.280,0.075)
		],["Bang"+k+"_0","Bang"+k+"_1"])
		layout._chain("Front"+k,layout.HEM,0,s,[
			Vector3(0.085,1.020,0.128),Vector3(0.108,0.905,0.168)
		],["Front"+k+"_0","Front"+k+"_1"])
		layout._chain("Back"+k,layout.HEM,0,s,[
			Vector3(0.095,1.020,-0.088),Vector3(0.125,0.900,-0.138)
		],["Back"+k+"_0","Back"+k+"_1"])
	# Decoupled Stage-2 Garment Topology:
	# 1. Short 16x4 periodic PBD tiered mini-skirt (y = 1.095 -> 0.700, 3 full free rows)
	layout.panel_top = 1.095
	layout.panel_bottom = 0.700
	layout.panel_center_z = 0.028
	layout.grid = layout.names.size()
	for j in layout.ROWS:
		var f: float = j/(layout.ROWS-1.0)
		var y := lerpf(layout.panel_top,layout.panel_bottom,f)
		for i in layout.COLUMNS:
			var a: float = i*TAU/layout.COLUMNS
			var rear := smoothstep(-0.15,-0.85,cos(a))
			var side_flare := absf(sin(a))
			var r := lerpf(0.150+0.118*f+0.026*side_flare*f,0.165+0.112*f,rear)
			layout.names.append("Panel_%02d_%d"%[i,j])
			layout.pivots.append(Vector3(r*sin(a),y,0.028+r*cos(a)))
	var hem_row: int = layout.grid+(layout.ROWS-1)*layout.COLUMNS
	# 2. Independent Open 2x6 Left Swallowtail Sheet (TailCoatL), pinned to live Panel hem cols 7 & 6
	var tail_l_pts := [
		Vector3(0.150,0.700,-0.238),Vector3(0.215,0.700,-0.238),
		Vector3(0.162,0.570,-0.270),Vector3(0.235,0.570,-0.305),
		Vector3(0.178,0.440,-0.320),Vector3(0.265,0.440,-0.365),
		Vector3(0.205,0.310,-0.400),Vector3(0.315,0.310,-0.455),
		Vector3(0.255,0.180,-0.555),Vector3(0.390,0.180,-0.585),
		Vector3(0.295,0.050,-0.710),Vector3(0.485,0.050,-0.735)
	]
	layout._xpbd_sheet("TailCoatL",layout.MANTLE,0,[hem_row+7,hem_row+6],2,6,tail_l_pts,1.15)
	# 3. Independent Open 2x6 Right Swallowtail Sheet (TailCoatR): col0=outer(-x), col1=inner(-x)
	#    so tangent u = col1 - col0 stays +X with identical outward normal winding!
	var tail_r_pts := []
	for r in 6:
		var p_in: Vector3 = tail_l_pts[r*2]
		var p_out: Vector3 = tail_l_pts[r*2+1]
		tail_r_pts.append(Vector3(-p_out.x,p_out.y,p_out.z))
		tail_r_pts.append(Vector3(-p_in.x,p_in.y,p_in.z))
	layout._xpbd_sheet("TailCoatR",layout.MANTLE,0,[hem_row+10,hem_row+9],2,6,tail_r_pts,1.15)
	# 4. Independent Open 2x5 Center-Back Gothic Bustle Sheet (Bustle), pinned to live Panel hem cols 9 & 7
	var bustle_pts := [
		Vector3(-0.088,0.700,-0.222),Vector3(0.088,0.700,-0.222),
		Vector3(-0.095,0.610,-0.260),Vector3(0.095,0.610,-0.260),
		Vector3(-0.115,0.520,-0.285),Vector3(0.115,0.520,-0.285),
		Vector3(-0.145,0.430,-0.330),Vector3(0.145,0.430,-0.330),
		Vector3(-0.175,0.340,-0.350),Vector3(0.175,0.340,-0.350)
	]
	layout._xpbd_sheet("Bustle",layout.MANTLE,0,[hem_row+9,hem_row+7],2,5,bustle_pts,0.92)
	# 5. Independent 5-link Left & Right Side Diamond Bow Sashes (SashL & SashR), starting cleanly
	#    where the side-skirt petal narrows into the hanging diamond ribbon (y = 0.640 -> 0.180)!
	var sash_l_pts := [
		Vector3(0.242,0.640,-0.010),Vector3(0.260,0.525,-0.022),Vector3(0.278,0.410,-0.044),
		Vector3(0.302,0.295,-0.078),Vector3(0.327,0.180,-0.097)
	]
	var sash_r_pts := []
	for p: Vector3 in sash_l_pts:
		sash_r_pts.append(Vector3(-p.x,p.y,p.z))
	layout._xpbd_strand("SashL",layout.SASH,0,hem_row+4,-1.0,sash_l_pts,1.18)
	layout._xpbd_strand("SashR",layout.SASH,0,hem_row+12,1.0,sash_r_pts,1.18)
