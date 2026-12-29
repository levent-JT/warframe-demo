extends RefCounted

@warning_ignore("unused_parameter")
static func populate(layout, id: String) -> void:
	# Decoupled Nahida Cloth Rig (133 joints):
	# - 6-link XPBD emerald side ponytail (Pony, chains[0]) with Hair<->LeafCape self-collision
	# - 16x4 periodic PBD lotus-petal bell-skirt (Panel_00_0..Panel_15_3) unifying Body1/Body2/charms
	# - 5x5 open 2D XPBD botanical leaf-wing cape (LeafCape, 25 joints, 16 aero quads!)
	layout._chain("Pony",layout.HAIR,2,-1.0,[
		Vector3(0.110,1.265,-0.072),Vector3(0.155,1.165,-0.100),Vector3(0.174,1.065,-0.132),
		Vector3(0.168,0.965,-0.145),Vector3(0.178,0.880,-0.170),Vector3(0.194,0.800,-0.202)
	],["+HairS L F01","+HairS L F02","+HairS L F03","+HairS L F04"],1.06)
	layout._chain("Temple",layout.FRINGE,2,1.0,[Vector3(0.105,1.079,-0.039),Vector3(0.087,1.009,0.005),Vector3(0.058,0.969,0.078)],
		["+HairS R F12","+HairS R F13","+HairS R F14"])
	for i in 2:
		var s := i*2.0-1.0
		var k := str(i)
		var d := " L " if i==0 else " R "
		var a := "+SkirtS"+d
		layout._chain("Back"+k,layout.HEM,0,s,[Vector3(0.098,0.765,-0.037),Vector3(0.148,0.642,-0.053)],
			[a+"C21",a+"C22"])
		layout.bindings[a+"C23"] = layout.slots["Back"+k]+1
		layout._chain("Front"+k,layout.HEM,0,s,[Vector3(0.065,0.773,0.106),Vector3(0.092,0.651,0.140)],[a+"E21",a+"E22"])
		layout._chain("Bang"+k,layout.FRINGE,2,s,[Vector3(0.110,1.110,0.030),Vector3(0.084,1.045,0.052)],["+HairS"+d+"E21","+HairS"+d+"E22"])
	# Map FBX rear center skirt bones into Back01 so _smooth_nahida_cloth captures 100% of skirt weight!
	for suffix in ["C11","C12","C13"]:
		layout.bindings["+SkirtB CB "+suffix] = layout.slots["Back0"]+1
	layout.panel_top = 0.785
	layout.panel_bottom = 0.405
	layout.panel_center_z = 0.015
	layout.grid = layout.names.size()
	for j in layout.ROWS:
		var f: float = j/(layout.ROWS-1.0)
		for i in layout.COLUMNS:
			var a: float = i*TAU/layout.COLUMNS
			var y := lerpf(layout.panel_top,layout.panel_bottom_at(a),f)
			var front_w := smoothstep(0.10,0.85,cos(a))
			var back_w := smoothstep(-0.10,-0.85,cos(a))
			var r_side := lerpf(0.118,0.236,f)
			var r_front := lerpf(0.115,0.200,f)
			var r_back := lerpf(0.108,0.252,f)
			var r := lerpf(lerpf(r_side,r_front,front_w),r_back,back_w)
			layout.names.append("Panel_%02d_%d"%[i,j])
			layout.pivots.append(Vector3(r*sin(a),y,layout.panel_center_z+r*cos(a)))
	# Independent 5x5 Open 2D XPBD Botanical Leaf-Wing Cape (cols -X -> +X, rows y=0.94 -> 0.38!)
	var leaf_pts := [
		Vector3(-0.150,0.940,-0.075),Vector3(-0.080,0.930,-0.082),Vector3(0.0,0.925,-0.088),Vector3(0.080,0.930,-0.082),Vector3(0.150,0.940,-0.075),
		Vector3(-0.230,0.775,-0.120),Vector3(-0.138,0.780,-0.135),Vector3(0.0,0.780,-0.165),Vector3(0.138,0.780,-0.135),Vector3(0.230,0.775,-0.120),
		Vector3(-0.280,0.640,-0.160),Vector3(-0.154,0.655,-0.200),Vector3(0.0,0.660,-0.222),Vector3(0.154,0.655,-0.200),Vector3(0.280,0.640,-0.160),
		Vector3(-0.330,0.500,-0.228),Vector3(-0.174,0.495,-0.312),Vector3(0.0,0.505,-0.298),Vector3(0.174,0.495,-0.312),Vector3(0.330,0.500,-0.228),
		Vector3(-0.375,0.425,-0.265),Vector3(-0.160,0.420,-0.355),Vector3(0.0,0.385,-0.360),Vector3(0.160,0.420,-0.355),Vector3(0.375,0.425,-0.265)
	]
	layout._xpbd_sheet("LeafCape",layout.MANTLE,1,[1,1,1,1,1],5,5,leaf_pts,1.28)
	var cape_root: int = layout.slots["LeafCape"]
	for suffix in ["C11","C12","C13","C14","C15"]:
		layout.bindings["+AmiceB CB "+suffix] = cape_root
	for side_s in [" L "," R "]:
		for suffix in ["C11","C12","C13","C14"]:
			layout.bindings["+AmiceB"+side_s+suffix] = cape_root
