extends RefCounted

# Shared storage belongs to the solver. Inheritance keeps indexed writes local,
# with no solver back-reference or per-particle property forwarding.
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const NUM_CAPS := 9
var pos := PackedVector3Array()
var floor_clear := PackedFloat32Array() # Per-particle floor clearance (accounts for off-axis geometry!)
var part_radius := PackedFloat32Array()
var collide_mask := PackedInt32Array() # bit0=head, bit1=torso/arms, bit2=legs, bit3=floor
var group_tag := PackedByteArray() # 0=other, 1=Hair, 2=TailCoatL, 3=TailCoatR, 4=Bustle, 5=Sash, 6=OuterSheet, 7=Sleeve, 8/9=LooseSleeveL/R
var _chest_right := Vector3.RIGHT
var _effective_inv_mass := PackedFloat32Array()
var _contact := PackedVector3Array()
var _pressure := PackedFloat32Array()
var _dirty := PackedByteArray()
var _panel_ctr := PackedVector3Array()
var _panel_rad := PackedFloat32Array()

# Cached body capsules (SoA + conservative AABB broadphase — skips ~98% narrow-phase math!)
var _cap_a := PackedVector3Array()
var _cap_ab := PackedVector3Array()
var _cap_inv_l2 := PackedFloat32Array()
var _cap_r0 := PackedFloat32Array()
var _cap_rdiff := PackedFloat32Array()
var _cap_min := PackedVector3Array()
var _cap_max := PackedVector3Array()
var _cap_bit := PackedInt32Array()
var _capsule_pad := 0.024
var _hair_free_idx := PackedInt32Array()
var _coat_l_free_idx := PackedInt32Array()
var _coat_r_free_idx := PackedInt32Array()
var _back_sheet_free_idx := PackedInt32Array()
var _outer_skirt_clear_idx := PackedInt32Array()

const HAIR_FACE_GAP := 0.034
const HAIR_EDGE_MARGIN := 0.009
const HAIR_MAX_PUSH := 0.008

func _setup_collision(count: int) -> void:
	_capsule_pad = 0.024
	for radius in part_radius:
		_capsule_pad = maxf(_capsule_pad, radius)
	_effective_inv_mass.resize(count)
	_contact.resize(pos.size())
	_pressure.resize(pos.size())
	_dirty.resize(pos.size())
	_panel_ctr.resize(Layout.ROWS)
	_panel_rad.resize(Layout.COLUMNS*Layout.ROWS)

	# Allocate fixed capsule broadphase arrays once
	_cap_a.resize(NUM_CAPS); _cap_ab.resize(NUM_CAPS); _cap_inv_l2.resize(NUM_CAPS)
	_cap_r0.resize(NUM_CAPS); _cap_rdiff.resize(NUM_CAPS)
	_cap_min.resize(NUM_CAPS); _cap_max.resize(NUM_CAPS)
	_cap_bit = PackedInt32Array([2,2,2,2,2,4,4,4,4])

func _build_capsule(idx: int,a: Vector3,b: Vector3,r0: float,r1: float,pad: float) -> void:
	var ab := b-a
	var rmax := maxf(r0,r1)+pad
	_cap_a[idx] = a
	_cap_ab[idx] = ab
	_cap_inv_l2[idx] = 1.0/maxf(ab.length_squared(),0.00001)
	_cap_r0[idx] = r0
	_cap_rdiff[idx] = r1-r0
	_cap_min[idx] = Vector3(minf(a.x,b.x)-rmax,minf(a.y,b.y)-rmax,minf(a.z,b.z)-rmax)
	_cap_max[idx] = Vector3(maxf(a.x,b.x)+rmax,maxf(a.y,b.y)+rmax,maxf(a.z,b.z)+rmax)

func _push_cached_capsule(p: Vector3,ci: int,pr: float,up: Vector3,plane: float) -> Vector3:
	# Conservative AABB broadphase — skips ~98.5% of narrow-phase capsule math!
	var bmin := _cap_min[ci]
	var bmax := _cap_max[ci]
	if p.x<bmin.x or p.x>bmax.x or p.y<bmin.y or p.y>bmax.y or p.z<bmin.z or p.z>bmax.z:
		return p
	var a := _cap_a[ci]
	var ab := _cap_ab[ci]
	var t := clampf((p-a).dot(ab)*_cap_inv_l2[ci],0.0,1.0)
	var d := p-(a+ab*t)
	var rad := _cap_r0[ci]+_cap_rdiff[ci]*t+pr
	var d2 := d.length_squared()
	if d2>=rad*rad: return p
	if d2>0.00000001:
		var push := d*(rad/sqrt(d2)-1.0)
		if up.dot(p+push)>=plane: return p+push
	var vert := up.dot(d)
	var lat := d-up*vert
	var len_l := lat.length()
	var dir := lat/len_l if len_l>0.0001 else up.cross(ab).normalized()
	if dir.is_zero_approx(): dir = up.cross(Vector3.RIGHT if absf(up.x)<0.8 else Vector3.BACK).normalized()
	return p+dir*(sqrt(maxf(0.0,rad*rad-vert*vert))-len_l)

func _record_contact(i: int, correction: Vector3) -> void:
	_contact[i] += correction
	_pressure[i] += correction.length()

# Restoring the exact length of a strand for skinning can pull a link back
# through a bent elbow. Slide the link along its reach sphere, keeping the
# floor constraint and the shared seam with the previous segment intact.
func fit_strand_arm(i: int, anchor: Vector3, p: Vector3, up: Vector3, plane: float) -> Vector3:
	if _pressure[i] <= 0.0: return p
	var reach := anchor.distance_to(p)
	if reach < 0.001: return p
	for ci in range(1,5):
		var q := _push_cached_capsule(p,ci,0.002,up,plane)
		if q == p: continue
		var normal := (q-p).normalized()
		var tangent := (p-anchor).slide(normal)
		if tangent.length_squared() < 0.000001: continue
		var h := clampf((q-anchor).dot(normal),-reach,reach)
		var span := sqrt(maxf(0.0,reach*reach-h*h))
		var target := normal*h + tangent.normalized()*span
		var shift := (target - (p-anchor)).limit_length(0.018)
		var trial := anchor + (p-anchor+shift).normalized()*reach
		if up.dot(trial) >= plane: p = trial
	return p

func _project_body(i: int,floor_up: Vector3,floor_dist: float,has_body: bool,
		head_c: Vector3,head_r: float,chest_pos: Vector3,chest_fwd: Vector3,record := true) -> void:
	var p := pos[i]
	var cm := collide_mask[i]
	var pr := part_radius[i]
	var pl := floor_dist+floor_clear[i]
	var before_c := p
	if (cm & 8)!=0:
		var fd := pl-floor_up.dot(p)
		if fd>0.0:
			p += floor_up*fd
	if has_body:
		if (cm & 1)!=0:
			var hd := p-head_c
			var h_r := head_r+pr
			var hd2 := hd.length_squared()
			if hd2<h_r*h_r:
				var outward := hd/sqrt(hd2) if hd2>1e-7 else floor_up
				p = head_c+outward*h_r
		# Stop the two loose sleeves crossing through the back during a spin.
		if group_tag[i] >= 8:
			var side := -_chest_right if group_tag[i] == 8 else _chest_right
			var gap := 0.15 - (p-chest_pos).dot(side)
			if gap > 0.0:
				p = _project_above_floor(p,side,gap,floor_up,pl)
		for ci in NUM_CAPS:
			if (cm & _cap_bit[ci])!=0:
				p = _push_cached_capsule(p,ci,pr,floor_up,pl)
		# Keep back capes (Nahida LeafCape, Keqing Cloak) behind coronal chest plane so
		# wide leaf/cloak wings never whip forward across chest/rifle on 360-deg jump spins!
		if group_tag[i]==6 or group_tag[i]>=8:
			var fwd_d := (p-chest_pos).dot(chest_fwd)
			if fwd_d>0.015:
				p = _project_above_floor(p,-chest_fwd,fwd_d-0.015,floor_up,pl)
			# The upper arm may push a shoulder panel back inside the spine
			# after the first capsule pass. Preserve the solid torso surface
			# before requesting any additional fabric thickness clearance.
			if p != before_c:
				p = _push_cached_capsule(p,0,0.0,floor_up,pl)
	if (cm & 8)!=0: p += floor_up*maxf(0.0,pl-floor_up.dot(p))
	if p != before_c:
		if record: _record_contact(i,p-before_c)
		pos[i] = p

# The back of a rolling character can face the ground. Project onto the
# intersection of both contact planes instead of dropping the back constraint
# and snapping the cape across the torso when the shoulder lifts.
static func _project_above_floor(p: Vector3, normal: Vector3, depth: float, up: Vector3, plane: float) -> Vector3:
	var target := p + normal * depth
	if up.dot(target) >= plane: return target
	var on_floor := p + up * (plane - up.dot(p))
	var tangent := normal.slide(up)
	var remaining := depth - normal.dot(on_floor - p)
	# Nearly parallel planes leave very little room to slide. Regularize
	# the tangent solve so a small normal gap cannot drive a long sweep.
	return on_floor + tangent * (maxf(0.0,remaining) / maxf(0.16,tangent.length_squared()))

func _solve_skirt_separation(skirt_top: Vector3,skirt_axis: Vector3,skirt_len: float,hip_inv_basis: Basis,floor_up: Vector3,floor_dist: float,dirty_only := false) -> void:
	# Keep outer capes (LeafCape, Cloak, Coat) & waist ribbons outside the live billowing 16x4 Panel skirt!
	const MARGIN := 0.016
	for idx in _outer_skirt_clear_idx:
		if _effective_inv_mass[idx]<=0.0 or (dirty_only and _dirty[idx]==0): continue
		var p := pos[idx]
		var along := (p-skirt_top).dot(skirt_axis)
		var fr := along/skirt_len
		if fr<-0.04 or fr>1.08: continue
		var rf_cl := clampf(fr,0.0,1.0)*float(Layout.ROWS-1)
		var r0 := mini(floori(rf_cl),Layout.ROWS-2)
		var rf := rf_cl-float(r0)
		var ctr := _panel_ctr[r0].lerp(_panel_ctr[r0+1],rf)
		var rad_v := (p-ctr).slide(skirt_axis)
		var dist := rad_v.length()
		if dist<0.001: continue
		# Map radial direction into hip-local azimuth matching Panel's 16 sectors (Layout.TURN flips X/Z!)
		var loc := hip_inv_basis*rad_v
		var ang := fposmod(atan2(-loc.x,-loc.z),TAU)*float(Layout.COLUMNS)/TAU
		var c0 := floori(ang)%Layout.COLUMNS
		var c1 := (c0+1)%Layout.COLUMNS
		var cf := ang-floorf(ang)
		var rad0 := lerpf(_panel_rad[r0*Layout.COLUMNS+c0],_panel_rad[r0*Layout.COLUMNS+c1],cf)
		var rad1 := lerpf(_panel_rad[(r0+1)*Layout.COLUMNS+c0],_panel_rad[(r0+1)*Layout.COLUMNS+c1],cf)
		var min_r := lerpf(rad0,rad1,rf)+MARGIN
		if dist<min_r:
			var cand := p+rad_v*((min_r-dist)/dist)
			if floor_up.dot(cand)>=floor_dist+floor_clear[idx]:
				if not dirty_only: _record_contact(idx,cand-p)
				pos[idx] = cand

# The spacing of the sheet vertices exceeds the hair thickness. Test each
# free hair segment against the two faces of a cell, including the pinned row.
# The strand ends are consecutive by construction (first free index >= 2).
func _separate_hair(surfaces: Array[Dictionary], up: Vector3, floor_dist: float, motion: float) -> void:
	if motion <= 0.0 or _hair_free_idx.is_empty() or surfaces.is_empty(): return
	const PAD := Vector3.ONE * (HAIR_FACE_GAP + HAIR_EDGE_MARGIN)
	var hair_lo := Vector3.INF
	var hair_hi := -Vector3.INF
	for end in _hair_free_idx:
		hair_lo = hair_lo.min(pos[end-1]).min(pos[end])
		hair_hi = hair_hi.max(pos[end-1]).max(pos[end])
	for sheet in surfaces:
		var cols: int = sheet.cols
		var first: int = sheet.first_p
		var rows: int = sheet.rows
		for row in rows - 1:
			for col in cols - 1:
				var i := first + row * cols + col
				var a := pos[i]
				var b := pos[i+1]
				var c := pos[i+cols]
				var d := pos[i+cols+1]
				var lo := a.min(b).min(c).min(d) - PAD
				var hi := a.max(b).max(c).max(d) + PAD
				if hi.y < hair_lo.y or lo.y > hair_hi.y or hi.z < hair_lo.z or lo.z > hair_hi.z: continue
				if hi.x < hair_lo.x or lo.x > hair_hi.x: continue
				for end in _hair_free_idx:
					if _effective_inv_mass[end] <= 0.0: continue
					var p := pos[end-1]
					var q := pos[end]
					if minf(p.y,q.y)>hi.y or maxf(p.y,q.y)<lo.y: continue
					if minf(p.z,q.z)>hi.z or maxf(p.z,q.z)<lo.z: continue
					if minf(p.x,q.x)>hi.x or maxf(p.x,q.x)<lo.x: continue
					_hair_face(end, a, b, c, up, floor_dist, motion)
					_hair_face(end, d, c, b, up, floor_dist, motion)

func _hair_face(end: int, a: Vector3, b: Vector3, c: Vector3, up: Vector3, floor_dist: float, motion: float) -> void:
	# Clip the projected segment against the three inward edge planes. This
	# catches a crossing even when neither endpoint is over the triangle.
	var normal := (b-a).cross(c-a)
	if normal.length_squared() < 1e-10: return
	normal = normal.normalized()
	var p := pos[end-1]
	var delta := pos[end] - p
	var height := (p-a).dot(normal)
	var slope := delta.dot(normal)
	if minf(height,height+slope) >= HAIR_FACE_GAP or maxf(height,height+slope) < -HAIR_FACE_GAP: return
	var low := 0.0
	var high := 1.0
	for edge in 3:
		var inward := normal.cross(b-a)
		var offset := (p-a).dot(inward) + HAIR_EDGE_MARGIN * inward.length()
		var rate := delta.dot(inward)
		if rate > 1e-8:
			low = maxf(low, -offset/rate)
		elif rate < -1e-8:
			high = minf(high, -offset/rate)
		elif offset < 0.0:
			return
		if low > high: return
		var tmp := a
		a = b
		b = c
		c = tmp
	var t := low if slope > 0.0 else high
	var penetration := HAIR_FACE_GAP - (height + t*slope)
	if penetration <= 0.0: return
	# Distribute the normal correction along the strand. Limit it when a
	# cloth edge sweeps in from the side, leaving the subsequent length and
	# body constraints room to settle without snapping the tips.
	var w0 := (1.0-t)*_effective_inv_mass[end-1]
	var w1 := t*_effective_inv_mass[end]
	var weight := (1.0-t)*w0 + t*w1
	if weight < 1e-6: return
	var push := normal * (motion * minf(penetration / weight, HAIR_MAX_PUSH / maxf(w0,w1)))
	if w0 > 0.0 and up.dot(p + push*w0) >= floor_dist + floor_clear[end-1]:
		pos[end-1] += push*w0
		_record_contact(end-1, push*w0)
	if w1 > 0.0 and up.dot(pos[end] + push*w1) >= floor_dist + floor_clear[end]:
		pos[end] += push*w1
		_record_contact(end, push*w1)

func _solve_self_collision(floor_up: Vector3,floor_dist: float) -> void:
	# 1. Twin swallowtails repel each other so TailCoatL never ghosts through TailCoatR on turns
	const TAIL_MIN := 0.052
	const TAIL_MIN2 := TAIL_MIN*TAIL_MIN
	for ia in _coat_l_free_idx:
		var pa := pos[ia]
		for ib in _coat_r_free_idx:
			var pb := pos[ib]
			var d := pb-pa
			var d2 := d.length_squared()
			if d2<TAIL_MIN2 and d2>0.0000001:
				var dist := sqrt(d2)
				var wa := _effective_inv_mass[ia]
				var wb := _effective_inv_mass[ib]
				if wa+wb<=0.0: continue
				var push := d*((TAIL_MIN-dist)/(dist*(wa+wb)))
				var qa := pa-push*wa
				var qb := pb+push*wb
				if wa>0.0 and floor_up.dot(qa)>=floor_dist+floor_clear[ia]:
					pos[ia] = qa; pa = qa
				if wb>0.0 and floor_up.dot(qb)>=floor_dist+floor_clear[ib]:
					pos[ib] = qb
	# 2. Long back hair drapes OVER the crimson swallowtails & bustle instead of clipping inside them
	const HAIR_COAT_MIN := 0.028
	const HAIR_COAT_MIN2 := HAIR_COAT_MIN*HAIR_COAT_MIN
	for ih in _hair_free_idx:
		var ph := pos[ih]
		for ic in _back_sheet_free_idx:
			var pc := pos[ic]
			var d := ph-pc
			var d2 := d.length_squared()
			if d2<HAIR_COAT_MIN2 and d2>0.0000001:
				var dist := sqrt(d2)
				var corr := d*((HAIR_COAT_MIN-dist)/dist)
				# Retain the 3:1 hair/silk bias, renormalizing around static endpoints.
				var wh := 3.0 if _effective_inv_mass[ih]>0.0 else 0.0
				var wc := 1.0 if _effective_inv_mass[ic]>0.0 else 0.0
				if wh+wc<=0.0: continue
				var qh := ph+corr*(wh/(wh+wc))
				var qc := pc-corr*(wc/(wh+wc))
				if wh>0.0 and floor_up.dot(qh)>=floor_dist+floor_clear[ih]:
					pos[ih] = qh; ph = qh
				if wc>0.0 and floor_up.dot(qc)>=floor_dist+floor_clear[ic]:
					pos[ic] = qc
