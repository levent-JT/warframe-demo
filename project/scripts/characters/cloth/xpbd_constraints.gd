extends "res://scripts/characters/cloth/cloth_collision.gd"

# Particle storage, pinned targets and structural constraints share the same
# packed arrays as collision. No solver references or array copies per pass.
var layout: Layout
# Unified SoA particle pool across all XPBD strands and multi-column open cloth sheets
var prev := PackedVector3Array()
var vel := PackedVector3Array()
var rest_local := PackedVector3Array()
var inv_mass := PackedFloat32Array()
var bone_idx := PackedInt32Array()
var anchor_bone := PackedInt32Array()
var anchor_pin := PackedVector3Array()
var pin_floor_clamp := PackedByteArray()
var shape_stiff := PackedFloat32Array()
var drag_coef := PackedFloat32Array()
var tip_factor := PackedFloat32Array()
var phase_seed := PackedFloat32Array()

# True XPBD distance constraints with Lagrange multiplier accumulation
var edge_a := PackedInt32Array()
var edge_b := PackedInt32Array()
var edge_len := PackedFloat32Array()
var edge_comp := PackedFloat32Array()
var edge_base := PackedInt32Array()
var edge_lambda := PackedFloat32Array()
var _struct_edges := PackedInt32Array() # Structural warp/weft edges for Rayleigh strain-rate damping

# Pre-allocated reusable per-frame scratch buffers (ZERO hot-loop allocations!)
var _goals := PackedVector3Array()
var _limited := PackedVector3Array()
var _margin := PackedFloat32Array()
var _warp_parent := PackedInt32Array()
var _aero_extra := PackedVector3Array()
var _edge_target := PackedFloat32Array()
var _edge_alpha := PackedFloat32Array()
var _wp := PackedVector3Array()
# Structural descriptors & temporal frame memory
var strands: Array[Dictionary] = []
var sheets: Array[Dictionary] = []
var strand_prev_rot: Array[Basis] = []
var sheet_prev_rot: Array[Basis] = []
var _has_prev_frames := false

var sleep_mask := 0

const Topology = preload("res://scripts/characters/cloth_topology.gd")
var _scales := PackedFloat32Array([1.,1.,1.])
var _rotations: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY,Basis.IDENTITY]
var _hair_roots := PackedInt32Array()
var _hair_bases := PackedInt32Array()
var _hair_rest := PackedVector3Array()
var _hair_dirs := PackedVector3Array()

func clear_topology() -> void:
	pos.clear(); prev.clear(); vel.clear(); rest_local.clear()
	inv_mass.clear(); bone_idx.clear(); anchor_bone.clear(); anchor_pin.clear()
	pin_floor_clamp.clear(); floor_clear.clear()
	shape_stiff.clear(); part_radius.clear(); drag_coef.clear(); collide_mask.clear(); group_tag.clear()
	tip_factor.clear(); phase_seed.clear()
	edge_a.clear(); edge_b.clear(); edge_len.clear(); edge_comp.clear(); edge_base.clear(); edge_lambda.clear()
	_struct_edges.clear()
	strands.clear(); sheets.clear()
	strand_prev_rot.clear(); sheet_prev_rot.clear()
	_hair_free_idx.clear(); _coat_l_free_idx.clear(); _coat_r_free_idx.clear()
	_back_sheet_free_idx.clear(); _outer_skirt_clear_idx.clear()

func register_struct_edge(edge_index: int) -> void:
	_struct_edges.append(edge_index)

func register_hair_free(pid: int) -> void:
	_hair_free_idx.append(pid)

func register_outer_skirt_clear(pid: int) -> void:
	_outer_skirt_clear_idx.append(pid)

func register_sheet_free(gtag: int, pid: int, clear_outer_skirt: bool) -> void:
	if gtag == 2:
		_coat_l_free_idx.append(pid)
	elif gtag == 3:
		_coat_r_free_idx.append(pid)
	_back_sheet_free_idx.append(pid)
	if clear_outer_skirt:
		_outer_skirt_clear_idx.append(pid)

func finalize_topology() -> void:
	var n: int = pos.size()
	_goals.resize(n)
	_aero_extra.resize(n)
	edge_lambda.resize(edge_a.size())
	_edge_target.resize(edge_a.size())
	_edge_alpha.resize(edge_a.size())
	strand_prev_rot.resize(n)
	sheet_prev_rot.resize(n)
	var longest := 0
	_hair_roots.clear()
	_hair_bases.clear()
	_hair_rest.clear()
	for strand in strands:
		longest = maxi(longest, strand.count)
		if strand.kind == Layout.HAIR:
			_hair_roots.append(strand.first_p)
			_hair_bases.append(strand.base_bone)
			_hair_rest.append(strand.rest_dirs[0])
	_hair_dirs.resize(_hair_roots.size())
	_wp.resize(longest)

func _setup_constraints(plan: Layout) -> void:
	layout = plan
	Topology.new().build(self,plan)
	_setup_collision(pos.size())
	_limited.resize(pos.size())
	_margin.resize(pos.size())
	_margin.fill(0.002)
	_warp_parent.resize(pos.size())
	_warp_parent.fill(-1)
	for e in _struct_edges:
		if edge_comp[e] == 0.0: _warp_parent[edge_b[e]] = edge_a[e]
		var budget := 0.013*edge_len[e]*plan.scale
		_margin[edge_a[e]] = minf(_margin[edge_a[e]],budget)
		_margin[edge_b[e]] = minf(_margin[edge_b[e]],budget)

func _update_pins(bones: Array[Transform3D], floor_up: Vector3, floor_dist: float) -> void:
	var count := pos.size()
	# Refresh both driver goals and effective masses at the substep timestamp.
	for i in count:
		_effective_inv_mass[i] = inv_mass[i] if (sleep_mask & (1 << group_tag[i]))==0 else 0.0
		var gp := bones[anchor_bone[i]]*anchor_pin[i]
		if pin_floor_clamp[i]!=0 and inv_mass[i]<=0.0:
			var pl := floor_dist+floor_clear[i]
			var fd := pl-floor_up.dot(gp)
			if fd>0.0: gp += floor_up*fd
		_goals[i] = gp

	# Stabilize open sheet root pins (r==0) around midpoint so Panel rotation/width drift
	# never stretches swallowtail/bustle roots to 1.4x while staying seamlessly attached to hem!
	for sh in sheets:
		var fp: int = sh.first_p
		var cols: int = sh.cols
		if cols==2:
			var p0 := _goals[fp]
			var p1 := _goals[fp+1]
			var rw: float = sh.root_w*_scales[sh.base_bone]
			var d := p1-p0
			var l := d.length()
			if l>0.0001:
				var clamped_l := clampf(l,rw*0.90,rw*1.08)
				if absf(clamped_l-l)>0.0001:
					var mid := (p0+p1)*0.5
					var dir := d*(0.5*clamped_l/l)
					var q0 := mid-dir
					var q1 := mid+dir
					var pl0 := floor_dist+floor_clear[fp]
					var pl1 := floor_dist+floor_clear[fp+1]
					var fd0 := pl0-floor_up.dot(q0)
					if fd0>0.0: q0 += floor_up*fd0
					var fd1 := pl1-floor_up.dot(q1)
					if fd1>0.0: q1 += floor_up*fd1
					_goals[fp] = q0
					_goals[fp+1] = q1

func _project_constraints(n_edges: int, floor_up: Vector3, floor_dist: float) -> void:
	for e in n_edges:
		var a := edge_a[e]
		var b := edge_b[e]
		var wa := _effective_inv_mass[a]
		var wb := _effective_inv_mass[b]
		var wsum := wa+wb
		if wsum<=0.0: continue
		var d := pos[b]-pos[a]
		var cur := d.length()
		if cur<0.00001: continue
		var alpha := _edge_alpha[e]
		var c_val := cur-_edge_target[e]
		var dl := (-c_val-alpha*edge_lambda[e])/(wsum+alpha)
		edge_lambda[e] += dl
		var delta := d*(dl/cur)
		if wa>0.0: pos[a] -= delta*wa
		if wb>0.0: pos[b] += delta*wb

	# Hair scalp-exit cone constraint on j==1 (<= 62 deg from cached rest exit tangent)
	const MAX_COS := 0.46947 # cos(62 deg)
	const MAX_SIN := 0.88295 # sin(62 deg)
	for hc in _hair_roots.size():
		var fp := _hair_roots[hc]
		if _effective_inv_mass[fp+1]<=0.0: continue
		var p0 := pos[fp]
		var p1 := pos[fp+1]
		var seg := p1-p0
		var sl := seg.length()
		if sl<0.0001: continue
		var rest_w := _hair_dirs[hc]
		var d := seg/sl
		if d.dot(rest_w)<MAX_COS:
			var tang := d.slide(rest_w)
			if tang.length_squared()<0.00001:
				tang = rest_w.cross(Vector3.RIGHT if absf(rest_w.x)<0.8 else Vector3.UP)
			var clamped_dir := (rest_w*MAX_COS+tang.normalized()*MAX_SIN).normalized()
			var cand := p0+clamped_dir*sl
			if floor_up.dot(cand)>=floor_dist+floor_clear[fp+1]:
				pos[fp+1] = cand


func _damp_edges(count: int, inv_h: float) -> void:
	for se in _struct_edges:
		var a := edge_a[se]
		var b := edge_b[se]
		var wa := _effective_inv_mass[a]
		var wb := _effective_inv_mass[b]
		var wsum := wa+wb
		if wsum<=0.0: continue
		var d := pos[b]-pos[a]
		var l2 := d.length_squared()
		if l2<0.000001: continue
		var n := d/sqrt(l2)
		var vn_raw := (vel[b]-vel[a]).dot(n)
		if absf(vn_raw)<=0.08: continue
		var j_imp := n*(vn_raw*0.14/wsum)
		if wa>0.0: vel[a] += j_imp*wa
		if wb>0.0: vel[b] -= j_imp*wb
	for i in count:
		if _pressure[i]>0.0: _contact_velocity(i,inv_h)

func _limit_strain(floor_up: Vector3,floor_dist: float) -> bool:
	var changed := false
	for e in _struct_edges:
		var a := edge_a[e]
		var b := edge_b[e]
		var wa := _effective_inv_mass[a]
		var wb := _effective_inv_mass[b]
		var wsum := wa+wb
		if wsum<=0.0: continue
		var d := pos[b]-pos[a]
		var cur := d.length()
		var warp_limit := 1.04 if group_tag[a]==7 else 1.07
		var lim := _edge_target[e]*(warp_limit if edge_comp[e]<=0.0 else 1.18)
		if cur>lim and cur>0.00001:
			var corr := d*((cur-lim)/(cur*wsum))
			if wa>0.0:
				var qa := pos[a]+corr*wa
				if floor_up.dot(qa)>=floor_dist+floor_clear[a]:
					pos[a] = qa
					_dirty[a] = 1
					changed = true
			if wb>0.0:
				var qb := pos[b]-corr*wb
				if floor_up.dot(qb)>=floor_dist+floor_clear[b]:
					pos[b] = qb
					_dirty[b] = 1
					changed = true
	return changed

# One friction ellipse per substep. Warp is the live strand/column direction.
# The normal correction bounds the available impulse, never reverses slip.
func _contact_velocity(i: int, inv_h: float) -> void:
	var amount := _pressure[i]*inv_h
	if amount < 0.0001: return
	var n := _contact[i].normalized()
	if n.is_zero_approx(): return
	var v := vel[i]
	var along := v.dot(n)
	var tangent := v-n*along
	var parent := _warp_parent[i]
	var axis := (pos[i]-pos[parent]).slide(n) if parent>=0 else Vector3.ZERO
	if axis.length_squared()<1e-9:
		axis = _rotations[anchor_bone[i] if anchor_bone[i]<3 else 0].x.slide(n)
	axis = axis.normalized()
	var warp := axis*tangent.dot(axis)
	var weft := tangent-warp
	var mu := 0.19 if group_tag[i]==1 else (0.15 if group_tag[i]==5 else 0.23)
	var speed := maxf(tangent.length(),0.00001)
	var slip := amount*mu/speed
	var impulse := warp*minf(1.0,slip)+weft*minf(1.0,slip*1.55)
	# Suppress projection bounce and remove inward velocity at the final contact.
	vel[i] = tangent-impulse+n*maxf(0.0,along-minf(amount*0.48,along*0.46))
