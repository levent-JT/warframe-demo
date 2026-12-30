extends RefCounted

const Layout = preload("res://scripts/characters/avatar_layout.gd")
# One setup-only builder. The solver owns the packed arrays throughout.
var pool
var layout: Layout

func build(solver, plan: Layout) -> void:
	pool = solver
	layout = plan
	pool.pos.clear(); pool.prev.clear(); pool.vel.clear(); pool.rest_local.clear()
	pool.inv_mass.clear(); pool.bone_idx.clear(); pool.anchor_bone.clear(); pool.anchor_pin.clear()
	pool.pin_floor_clamp.clear(); pool.floor_clear.clear()
	pool.shape_stiff.clear(); pool.part_radius.clear(); pool.drag_coef.clear(); pool.collide_mask.clear(); pool.group_tag.clear()
	pool.tip_factor.clear(); pool.phase_seed.clear()
	pool.edge_a.clear(); pool.edge_b.clear(); pool.edge_len.clear(); pool.edge_comp.clear(); pool.edge_base.clear(); pool.edge_lambda.clear(); pool._struct_edges.clear()
	pool.strands.clear(); pool.sheets.clear()
	pool.strand_prev_rot.clear(); pool.sheet_prev_rot.clear()
	pool._hair_free_idx.clear(); pool._coat_l_free_idx.clear(); pool._coat_r_free_idx.clear(); pool._back_sheet_free_idx.clear(); pool._outer_skirt_clear_idx.clear()

	for link in plan.chains:
		var kind: int = link.kind
		if kind not in [Layout.HAIR,Layout.SASH,Layout.MANTLE]:
			continue
		_add_strand(link.first,link.count,link.base,kind,link.side,link.get("pin_bone",-1),link.get("drag_mul",1.0))

	for link in plan.xpbd_strands:
		_add_strand(link.first,link.count,link.base,link.kind,link.side,link.get("pin_bone",-1),link.get("drag_mul",1.0))

	for sh in plan.xpbd_sheets:
		_add_sheet(sh.first,sh.cols,sh.rows,sh.base,sh.get("pin_bones",[]),sh.kind,sh.get("drag_mul",1.0))

	var n: int = pool.pos.size()
	pool._goals.resize(n)
	pool._aero_extra.resize(n)
	pool.edge_lambda.resize(pool.edge_a.size())
	pool._edge_target.resize(pool.edge_a.size())
	pool._edge_alpha.resize(pool.edge_a.size())
	pool.strand_prev_rot.resize(n)
	pool.sheet_prev_rot.resize(n)

	var longest := 0
	pool._hair_roots.clear()
	pool._hair_bases.clear()
	pool._hair_rest.clear()
	for strand in pool.strands:
		longest = maxi(longest,strand.count)
		if strand.kind == Layout.HAIR:
			pool._hair_roots.append(strand.first_p)
			pool._hair_bases.append(strand.base_bone)
			pool._hair_rest.append(strand.rest_dirs[0])
	pool._hair_dirs.resize(pool._hair_roots.size())
	pool._wp.resize(longest)

func _add_particle(b_idx: int,rest_p: Vector3,im: float,anch: int,a_pin: Vector3,p_clamp: int,f_clr: float,stiff: float,rad: float,drg: float,cmask: int,gtag: int,tip_f := 0.0,p_seed := 0.0) -> int:
	var idx: int = pool.pos.size()
	pool.pos.append(Vector3.ZERO)
	pool.prev.append(Vector3.ZERO)
	pool.vel.append(Vector3.ZERO)
	pool.rest_local.append(rest_p)
	pool.inv_mass.append(im)
	pool.bone_idx.append(b_idx)
	pool.anchor_bone.append(anch)
	pool.anchor_pin.append(a_pin)
	pool.pin_floor_clamp.append(p_clamp)
	pool.floor_clear.append(f_clr)
	pool.shape_stiff.append(stiff)
	pool.part_radius.append(rad)
	pool.drag_coef.append(drg)
	pool.collide_mask.append(cmask)
	pool.group_tag.append(gtag)
	pool.tip_factor.append(tip_f)
	pool.phase_seed.append(p_seed)
	return idx

func _add_edge(a: int,b: int,comp: float,base_b: int) -> void:
	var d: float = pool.rest_local[a].distance_to(pool.rest_local[b])
	if d<0.0005: return
	var ei: int = pool.edge_a.size()
	pool.edge_a.append(a)
	pool.edge_b.append(b)
	pool.edge_len.append(d)
	pool.edge_comp.append(comp)
	pool.edge_base.append(base_b)
	if comp<0.0001:
		pool._struct_edges.append(ei)

func _add_strand(first_b: int,count: int,base_b: int,kind: int,side: float,pin_b: int,drag_mul: float) -> void:
	if count<2: return
	var first_p: int = pool.pos.size()
	var rest_dirs: Array[Vector3] = []
	var rest_sides: Array[Vector3] = []
	var rest_frames_t: Array[Basis] = []
	var seg_lens := PackedFloat32Array()
	var cmask := (1 | 2 | 4 | 8) if kind==Layout.HAIR else (2 | 4 | 8)
	var base_drag := (1.42 if kind==Layout.SASH else (1.18 if kind==Layout.HAIR else 1.08))*drag_mul
	var rad := 0.022 if kind==Layout.HAIR else 0.020
	var goal_anch := pin_b if pin_b>=0 else base_b
	var p_clamp := 1 if pin_b>=0 else 0
	var gtag := 1 if kind==Layout.HAIR else (5 if kind==Layout.SASH else 0)
	var total_len := 0.0
	for j in count-1:
		total_len += layout.pivots[first_b+j].distance_to(layout.pivots[first_b+j+1])
	var len_norm := clampf(0.55/maxf(0.35,total_len),0.78,1.15)
	# Deterministic per-strand phase & aero variance so multi-lock hair & ribbons separate organically!
	var strand_id: int = pool.strands.size()
	var s_phase := float(strand_id) * 1.93 + side * 1.37 + float(kind) * 0.71
	var s_drag_var := 0.90 + 0.24 * fposmod(float(strand_id) * 0.6180339 + maxf(0.0, side) * 0.27, 1.0)
	for j in count:
		var bi := first_b+j
		var rp := layout.pivots[bi]
		var f := float(j)/float(count-1)
		var im := 0.0 if j==0 else lerpf(1.12,0.88,f)
		var stiff := 0.0
		if j>0:
			# Firm sculpted roots, freed silky lower lengths & tips for sweeping anime arcs!
			var s_root := 0.145 if kind==Layout.MANTLE else (0.155 if kind==Layout.HAIR else 0.105)
			var s_tip := 0.038 if kind==Layout.MANTLE else (0.036 if kind==Layout.HAIR else 0.026)
			stiff = lerpf(s_root,s_tip,pow(f,0.72))*len_norm
		var p_mask := (cmask & ~1) if (kind==Layout.HAIR and j<=1) else cmask
		# Off-axis floor clearance accounts for Sash ribbon width so baked mesh stays above ground!
		var f_clr := (0.042 if (kind==Layout.SASH and layout.wide_drape) else 0.024)
		var pid := _add_particle(bi,rp,im,goal_anch,rp,p_clamp,f_clr,stiff,rad,base_drag*s_drag_var*(0.76+0.68*f),p_mask,gtag,f,s_phase)
		if kind==Layout.HAIR and j>=2:
			pool._hair_free_idx.append(pid)
		elif j>=1 and (kind==Layout.MANTLE or (kind==Layout.SASH and goal_anch<=2)) and layout.grid>=0:
			pool._outer_skirt_clear_idx.append(pid)
		var next_rp := layout.pivots[bi+1] if j<count-1 else (rp+(rp-layout.pivots[bi-1]))
		var delta := next_rp-rp
		var dir := delta.normalized()
		if dir.is_zero_approx(): dir = Vector3.DOWN
		var ref_v := Vector3.RIGHT if absf(dir.x)<0.8 else Vector3.UP
		var r_side := dir.cross(ref_v).normalized()
		var r_bin := dir.cross(r_side).normalized()
		rest_dirs.append(dir)
		rest_sides.append(r_side)
		rest_frames_t.append(Basis(dir,r_side,r_bin).transposed())
		if j<count-1:
			seg_lens.append(delta.length())
	for j in count-1:
		_add_edge(first_p+j,first_p+j+1,0.0,base_b) # Hard inextensible warp
	for j in count-2:
		# Re-calibrated compliance for true XPBD Lagrange multipliers
		_add_edge(first_p+j,first_p+j+2,0.0011 if kind==Layout.SASH else 0.00055,base_b)
	pool.strands.append({
		"first_p":first_p,"count":count,"bone_first":first_b,
		"base_bone":base_b,"pin_bone":goal_anch,"kind":kind,"side":side,
		"rest_dirs":rest_dirs,"rest_sides":rest_sides,
		"rest_frames_t":rest_frames_t,"seg_lens":seg_lens
	})

func _add_sheet(first_b: int,cols: int,rows: int,base_b: int,pin_bones: Array,kind: int,drag_mul: float) -> void:
	if cols<2 or rows<2: return
	var first_p: int = pool.pos.size()
	var cmask := 2 | 4 | 8 # torso/arms + legs + floor
	var sname := layout.names[first_b]
	var gtag := 2 if sname.begins_with("TailCoatL") else (3 if sname.begins_with("TailCoatR") else (4 if sname.begins_with("Bustle") else 6))
	var is_bustle := gtag==4
	var is_outer := gtag==6
	var sheet_id: int = pool.sheets.size()
	for r in rows:
		var f := float(r)/float(rows-1)
		for c in cols:
			var bi := first_b+r*cols+c
			var rp := layout.pivots[bi]
			var anch := int(pin_bones[c]) if c<pin_bones.size() else base_b
			var im := 0.0 if r==0 else lerpf(1.08,0.88,f)
			# Firm shoulder/waist attachment, fluid billowing lower cape & swallowtail hems!
			var stiff := 0.0 if r==0 else lerpf(0.105,0.016,pow(f,0.76))
			var col_phase := float(sheet_id) * 2.15 + float(c) * 1.12
			# Bustle bottom charms & lower swallowtail/leaf-cape tips carry extra floor clearance for off-axis mesh!
			var f_clr := (0.048 if (is_bustle and r>=2) else (0.036 if r>=rows-2 else 0.026))
			var pid := _add_particle(bi,rp,im,anch,rp,1,f_clr,stiff,0.018,1.42*drag_mul*(0.72+0.82*f),cmask,gtag,f,col_phase)
			if r>=1:
				if gtag==2: pool._coat_l_free_idx.append(pid)
				elif gtag==3: pool._coat_r_free_idx.append(pid)
				pool._back_sheet_free_idx.append(pid)
				if (is_outer or base_b==1) and layout.grid>=0:
					pool._outer_skirt_clear_idx.append(pid)
	# True XPBD compliance: firm weft width (0.000035), crisp shear (0.00018), vertical & horizontal bend!
	for r in rows:
		for c in cols:
			var p := first_p+r*cols+c
			if c+1<cols and r>0:
				_add_edge(p,p+1,0.000035,base_b)
			if c+2<cols and r>0:
				# Lateral camber bending preserves leaf/cape arch stiffness across multi-column sheets!
				_add_edge(p,p+2,0.00055,base_b)
			if r+1<rows:
				_add_edge(p,p+cols,0.0,base_b)
				if c+1<cols:
					_add_edge(p,p+cols+1,0.00018,base_b)
					_add_edge(p+1,p+cols,0.00018,base_b)
			if r+2<rows:
				_add_edge(p,p+cols*2,0.00085,base_b)
	# Precompute rest root width and source-coord tangent frames
	var root_w: float = pool.rest_local[first_p].distance_to(pool.rest_local[first_p+cols-1])
	var rest_inv: Array[Basis] = []
	var rest_n: Array[Vector3] = []
	for r in rows:
		for c in cols:
			var c_lo := maxi(0,c-1)
			var c_hi := mini(cols-1,c+1)
			var r_lo := maxi(0,r-1)
			var r_hi := mini(rows-1,r+1)
			var u: Vector3 = (pool.rest_local[first_p+r*cols+c_hi]-pool.rest_local[first_p+r*cols+c_lo]).normalized()
			var v: Vector3 = (pool.rest_local[first_p+r_hi*cols+c]-pool.rest_local[first_p+r_lo*cols+c]).normalized()
			if u.is_zero_approx(): u = Vector3.RIGHT
			if v.is_zero_approx(): v = Vector3.DOWN
			var n := v.cross(u).normalized()
			if n.is_zero_approx(): n = Vector3.BACK
			u = n.cross(v).normalized()
			rest_inv.append(Basis(u,v,n).transposed())
			rest_n.append(n)
	pool.sheets.append({
		"first_p":first_p,"cols":cols,"rows":rows,"base_bone":base_b,
		"kind":kind,"root_w":root_w,"rest_inv":rest_inv,"rest_n":rest_n
	})
