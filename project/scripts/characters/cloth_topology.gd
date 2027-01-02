extends RefCounted

const Layout = preload("res://scripts/characters/avatar_layout.gd")
# One setup-only builder. The solver owns the packed arrays throughout.
var pool
var layout: Layout

func build(solver, plan: Layout) -> void:
	pool = solver
	layout = plan
	pool.clear_topology()

	for link in plan.chains:
		var kind: int = link.kind
		if kind not in [Layout.HAIR,Layout.SASH,Layout.MANTLE]:
			continue
		_add_strand(link.first,link.count,link.base,kind,link.side,link.get("pin_bone",-1),link.get("drag_mul",1.0))

	for link in plan.xpbd_strands:
		_add_strand(link.first,link.count,link.base,link.kind,link.side,link.get("pin_bone",-1),link.get("drag_mul",1.0),link.hang_angle)

	for sh in plan.xpbd_sheets:
		_add_sheet(sh.first,sh.cols,sh.rows,sh.base,sh.get("pin_bones",[]),sh.kind,sh.get("drag_mul",1.0))

	pool.finalize_topology()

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
		pool.register_struct_edge(ei)

func _add_strand(first_b: int,count: int,base_b: int,kind: int,side: float,pin_b: int,drag_mul: float,hang_angle:=0.0) -> void:
	if count<2: return
	var first_p: int = pool.pos.size()
	var rest_dirs: Array[Vector3] = []
	var rest_sides: Array[Vector3] = []
	var rest_frames_t: Array[Basis] = []
	var seg_lens := PackedFloat32Array()
	var cmask := (1 | 2 | 4 | 8) if kind==Layout.HAIR or base_b==2 else (2 | 4 | 8)
	var base_drag := (1.42 if kind==Layout.SASH else (1.18 if kind==Layout.HAIR else 1.08))*drag_mul
	var rad := 0.022 if kind==Layout.HAIR else 0.020
	var goal_anch := pin_b if pin_b>=0 else base_b
	var p_clamp := 1 if pin_b>=0 else 0
	var gtag := 1 if kind==Layout.HAIR else (5 if kind==Layout.SASH else 0)
	var hanging := hang_angle != 0.0
	var hang := Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, hang_angle)
	if hanging: gtag = 8 if side < 0.0 else 9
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
		var goal := rp
		if hanging:
			# Preserve the authored sleeve length and shoulder seam. Only the
			# equilibrium shape changes, the mesh still binds in its source pose.
			var root := layout.pivots[first_b]
			goal = root + hang * (rp-root)
			rad = lerpf(0.043, 0.056, f)
			f_clr = rad + 0.014
			stiff *= 1.8
		var pid := _add_particle(bi,rp,im,goal_anch,goal,p_clamp,f_clr,stiff,rad,base_drag*s_drag_var*(0.76+0.68*f),p_mask,gtag,f,s_phase)
		if kind==Layout.HAIR and j>=2:
			pool.register_hair_free(pid)
		elif j>=1 and (kind==Layout.MANTLE or (kind==Layout.SASH and goal_anch<=2)) and layout.grid>=0:
			pool.register_outer_skirt_clear(pid)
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
	# A cuff crosses the chest as the elbow folds. It must not inherit
	# the plane that keeps a back-mounted cloak behind the torso.
	if sname.begins_with("Sleeve"): gtag = 7
	var is_bustle := gtag==4
	var is_outer := gtag==6
	var loose_coat := is_outer and layout.slots.has("CoatSleeveL")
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
			# A reinforced cuff carries the fabric past the elbow.
			if gtag == 7: stiff *= 1.6
			var col_phase := float(sheet_id) * 2.15 + float(c) * 1.12
			# Bustle bottom charms & lower swallowtail/leaf-cape tips carry extra floor clearance for off-axis mesh!
			var f_clr := (0.048 if (is_bustle and r>=2) else (0.036 if r>=rows-2 else 0.026))
			var radius := 0.018
			if loose_coat and r == 1 and (c == 0 or c == cols-1):
				# The broad lapel projects forward of the centre of its panel.
				radius = 0.057
			var pid := _add_particle(bi,rp,im,anch,rp,1,f_clr,stiff,radius,1.42*drag_mul*(0.72+0.82*f),cmask,gtag,f,col_phase)
			if r>=1:
				pool.register_sheet_free(gtag, pid, (is_outer or base_b==1) and layout.grid>=0)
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
