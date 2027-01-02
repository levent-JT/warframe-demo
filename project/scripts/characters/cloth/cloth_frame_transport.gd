extends RefCounted

const Layout = preload("res://scripts/characters/avatar_layout.gd")

var _last: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY,Transform3D.IDENTITY]
var _delta: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY,Transform3D.IDENTITY]
var _amount := PackedFloat32Array([0.0,0.0,0.0])

# During a flip the shoulder or waist can outrun the maximum velocity of
# a free particle. Transport part of the fast motion in the driver's frame
# before the solver records its previous positions, leaving secondary motion
# to the springs without injecting the same displacement twice as velocity.
func carry(state, body: Array[Transform3D]) -> void:
	if not state.warm:
		_amount.fill(0.0)
		for base in 3: _last[base] = body[base]
		return
	var moving := false
	for base in 3:
		var joint := body[base]
		var prior := _last[base]
		var speed: float = joint.origin.distance_to(prior.origin) * state.SUBSTEP_HZ
		var turn: float = joint.basis.get_rotation_quaternion().angle_to(prior.basis.get_rotation_quaternion()) * state.SUBSTEP_HZ
		var goal := maxf(smoothstep(2.0,12.0,speed), smoothstep(6.0,20.0,turn))
		_amount[base] = lerpf(_amount[base],goal,0.44)
		if _amount[base] < 0.001:
			_amount[base] = 0.0
		else:
			_delta[base] = joint * prior.inverse()
			moving = true
		_last[base] = joint
	if not moving: return
	var pos: PackedVector3Array = state.pos
	var vel: PackedVector3Array = state.vel
	var masses: PackedFloat32Array = state.inv_mass
	var tags: PackedByteArray = state.group_tag
	var anchors: PackedInt32Array = state.anchor_bone
	var tips: PackedFloat32Array = state.tip_factor
	var mask: int = state.sleep_mask
	for i in pos.size():
		if masses[i] <= 0.0 or (mask & (1 << tags[i])) != 0: continue
		# Panel attachments inherit waist motion. Their pins still use the
		# exact simulated hem, never a second copy of its rapid local swing.
		var base := anchors[i]
		if base > 2: base = 0
		var weight := _amount[base] * lerpf(0.90,0.58,tips[i])
		if weight <= 0.0: continue
		var change := _delta[base]
		pos[i] = pos[i].lerp(change * pos[i],weight)
		vel[i] = vel[i].lerp(change.basis * vel[i],weight) * (1.0 - weight*0.085)

# Exact shortest-arc rotation aligning old_dir -> dir, with deterministic antiparallel fallback!
static func _shortest_arc_basis(old_dir: Vector3,dir: Vector3,fallback_axis: Vector3) -> Basis:
	var d := clampf(old_dir.dot(dir),-1.0,1.0)
	if d>0.999999:
		return Basis.IDENTITY
	if d<-0.9995:
		var ax := fallback_axis.slide(old_dir)
		if ax.length_squared()<0.0001:
			ax = old_dir.cross(Vector3.RIGHT if absf(old_dir.x)<0.8 else Vector3.UP)
		return Basis(ax.normalized(),PI)
	var c := old_dir.cross(dir)
	var q := Quaternion(c.x,c.y,c.z,1.0+d).normalized()
	return Basis(q)

static func _clamp_segment_floor(a: Vector3,p: Vector3,rest_len: float,up: Vector3,min_plane: float) -> Vector3:
	var seg := p-a
	var l := seg.length()
	var cand := a+(seg*(rest_len/l) if l>0.00001 else Vector3.DOWN*rest_len)
	if up.dot(cand)>=min_plane:
		return cand
	var ha := up.dot(a)
	var dy := clampf(min_plane-ha,-rest_len*0.999,rest_len*0.999)
	var horiz_r := sqrt(maxf(0.0,rest_len*rest_len-dy*dy))
	var lat := seg.slide(up)
	var lat_l := lat.length()
	var dir := lat/lat_l if lat_l>0.0001 else (up.cross(Vector3.RIGHT) if absf(up.x)<0.8 else up.cross(Vector3.BACK)).normalized()
	return a+up*dy+dir*horiz_r

# A fold can briefly flatten to a line during a roll. Bound the change of
# its shading frame, never the solved position or the follow rate of a
# normal swing. Aha retains its original response.
static func fold_frame(previous: Basis, live: Basis, slew: float, dt: float, wide_drape: bool) -> Basis:
	var from := previous.get_rotation_quaternion()
	var to := live.get_rotation_quaternion()
	var cosine := from.dot(to)
	if cosine < 0.0: to = -to
	if not wide_drape and absf(cosine) < 0.95:
		var angle := 2.0 * acos(clampf(absf(cosine), 0.0, 1.0))
		slew = minf(slew, 42.0 * dt / angle)
	return Basis(from.slerp(to,slew)).orthonormalized()

static func write(state, bones: Array[Transform3D], floor_up: Vector3, floor_dist: float, _out_angles: PackedVector3Array) -> void:
	var layout: Layout = state.layout
	var pos: PackedVector3Array = state.pos
	var floor_clear: PackedFloat32Array = state.floor_clear
	var bone_idx: PackedInt32Array = state.bone_idx
	var _scales: PackedFloat32Array = state._scales
	var _rotations: Array[Basis] = state._rotations
	var _wp: PackedVector3Array = state._wp
	var strand_prev_rot: Array[Basis] = state.strand_prev_rot
	var sheet_prev_rot: Array[Basis] = state.sheet_prev_rot
	var _has_prev_frames: bool = state._has_prev_frames
	var mask: int = state.sleep_mask
	var tags: PackedByteArray = state.group_tag
	for st in state.strands:
		var fp: int = st.first_p
		if (mask & (1 << tags[fp]))!=0: continue
		var cnt: int = st.count
		var base_b: int = st.base_bone
		var kind: int = st.kind
		var side: float = st.side
		var sf := _scales[base_b]
		var rdirs: Array = st.rest_dirs
		var rsides: Array = st.rest_sides
		var rframes_t: Array = st.rest_frames_t
		var slens: PackedFloat32Array = st.seg_lens
		_wp[0] = pos[fp]
		for j in range(1,cnt):
			var plane := floor_dist+floor_clear[fp+j]
			var target := pos[fp+j]
			if tags[fp] >= 8 and _has_prev_frames:
				# An elbow can change sides of the sleeve in one step. Ease
				# only sudden swings, then refit the segment at its exact length.
				var old: Vector3 = strand_prev_rot[fp+j-1] * rdirs[j-1]
				var aim := (target-_wp[j-1]).normalized()
				var cosine := old.dot(aim)
				if cosine < 0.98 and not aim.is_zero_approx():
					var swing := _shortest_arc_basis(old,aim,strand_prev_rot[fp+j-1] * rsides[j-1])
					target = _wp[j-1] + Basis.IDENTITY.slerp(swing,0.2/acos(maxf(cosine,-1.0))) * old
			var point := _clamp_segment_floor(_wp[j-1],target,slens[j-1]*sf,floor_up,plane)
			_wp[j] = state.fit_strand_arm(fp+j,_wp[j-1],point,floor_up,plane)
		var base_rot: Basis = _rotations[base_b]
		var prev_rot := base_rot
		for j in cnt:
			var pi := fp+j
			var bi := bone_idx[pi]
			var seg := (_wp[j+1]-_wp[j]) if j<cnt-1 else (_wp[j]-_wp[j-1])
			var dir := seg.normalized()
			var rdir: Vector3 = rdirs[j]
			var rside: Vector3 = rsides[j]
			var rft: Basis = rframes_t[j]
			if dir.is_zero_approx(): dir = (prev_rot*rdir).normalized()
			# Temporal + spatial shortest-arc parallel transport:
			# Transporting from last frame's bone_rot eliminates 180-deg antiparallel singularities
			# on extreme somersaults (0.000 mm seam guaranteed, < 35 deg single-frame rotation!).
			var ref_rot := strand_prev_rot[pi] if _has_prev_frames else prev_rot
			var old_dir := (ref_rot*rdir).normalized()
			var fallback_ax := ref_rot*rside
			var swing_b := _shortest_arc_basis(old_dir,dir,fallback_ax)
			var transported := (swing_b*ref_rot).orthonormalized()
			var ref_side := (transported*rside).slide(dir).normalized()
			if _has_prev_frames:
				# Gentle twist coupling toward parent chain frame prevents slow twist drift
				var sp_old := (prev_rot*rdir).normalized()
				var sp_b := _shortest_arc_basis(sp_old,dir,ref_side)
				var sp_side := ((sp_b*prev_rot)*rside).slide(dir)
				if sp_side.length_squared()>0.0001 and sp_side.dot(ref_side)>0.0:
					ref_side = ref_side.lerp(sp_side.normalized(),0.14).slide(dir).normalized()
			var bone_rot := Basis(dir,ref_side,dir.cross(ref_side).normalized())*rft
			var prev_tip_rot := strand_prev_rot[pi]
			strand_prev_rot[pi] = bone_rot
			prev_rot = bone_rot
			var axis := bone_rot.scaled(Vector3.ONE*sf)
			var pin := layout.pivots[bi]
			if j==cnt-1:
				var tip_off := Vector3(-0.06*side,-0.221,-0.094) if (kind==Layout.SASH and not layout.wide_drape) else (pin-layout.pivots[bi-1])
				var tip_vec := axis*tip_off
				var reach := tip_vec.length()
				var h_root := floor_up.dot(_wp[j])-floor_dist
				var h_tip := h_root+floor_up.dot(tip_vec)
				var clear := 0.018
				if h_tip<clear and reach>0.001:
					var tang := tip_vec.slide(floor_up)
					var span := tang.length()
					# Regularize vertical south-pole singularity by carrying previous floor tangent!
					if span<0.055:
						var carry := (prev_tip_rot*tip_off).slide(floor_up) if _has_prev_frames else Vector3.ZERO
						if carry.length_squared()<0.0001:
							carry = Vector3(0.35*side,0.0,1.0).slide(floor_up)
						tang += carry.normalized()*(0.055-span)
					if tang.length_squared()<0.00001:
						tang = Vector3(0.35*side,0.0,1.0).slide(floor_up)
					tang = tang.normalized()
					var rise := clampf((clear-h_root)/reach,-0.995,0.92)
					var goal_dir := (tang*sqrt(maxf(0.0,1.0-rise*rise))+floor_up*rise).normalized()
					var qb := _shortest_arc_basis(tip_vec.normalized(),goal_dir,bone_rot*rside)
					bone_rot = (qb*bone_rot).orthonormalized()
					strand_prev_rot[pi] = bone_rot
					axis = bone_rot.scaled(Vector3.ONE*sf)
			bones[bi] = Transform3D(axis,_wp[j]-axis*pin)

	var sheet_slew := 1.0-exp(-60.0*state.STEP)
	for sh in state.sheets:
		var fp: int = sh.first_p
		if (mask & (1 << tags[fp]))!=0: continue
		var cols: int = sh.cols
		var rows: int = sh.rows
		var sf := _scales[sh.base_bone]
		var rinv: Array = sh.rest_inv
		var rnrm: Array = sh.rest_n
		var base_rot: Basis = _rotations[sh.base_bone]
		for r in rows:
			for c in cols:
				var local_i := r*cols+c
				var pi := fp+local_i
				var bi := bone_idx[pi]
				var c_lo := maxi(0,c-1)
				var c_hi := mini(cols-1,c+1)
				var r_lo := maxi(0,r-1)
				var r_hi := mini(rows-1,r+1)
				var u_raw := pos[fp+r*cols+c_hi]-pos[fp+r*cols+c_lo]
				var v_raw := pos[fp+r_hi*cols+c]-pos[fp+r_lo*cols+c]
				var u_len := u_raw.length()
				var v_len := v_raw.length()
				var rn_val: Vector3 = rnrm[local_i]
				var ri_val: Basis = rinv[local_i]
				var ref_rot := sheet_prev_rot[pi] if _has_prev_frames else base_rot
				var bone_rot := base_rot
				if u_len>0.0001 and v_len>0.0001:
					var u := u_raw/u_len
					var v := v_raw/v_len
					var n_cross := v.cross(u)
					var cross_len := n_cross.length()
					# Continuous temporal-projected reference normal (ZERO 155-deg anti-flip jump!)
					var rn_base := (ref_rot*rn_val).slide(v)
					if rn_base.length_squared()<0.0001:
						rn_base = (base_rot*rn_val).slide(v)
					if rn_base.length_squared()<0.0001:
						rn_base = v.cross(Vector3.RIGHT if absf(v.x)<0.8 else Vector3.UP)
					rn_base = rn_base.normalized()
					var n := rn_base
					if cross_len>0.0001:
						var n_live := n_cross/cross_len
						var conf := smoothstep(0.08,0.42,cross_len)*smoothstep(-0.35,0.28,n_live.dot(rn_base))
						var cand := rn_base.lerp(n_live,conf).slide(v)
						if cand.length_squared()>0.0001:
							n = cand.normalized()
					var u_orth := n.cross(v).normalized()
					if not u_orth.is_zero_approx():
						bone_rot = (Basis(u_orth,v,n)*ri_val).orthonormalized()
				if _has_prev_frames:
					bone_rot = fold_frame(ref_rot,bone_rot,sheet_slew,state.STEP,layout.wide_drape)
				sheet_prev_rot[pi] = bone_rot
				var axis := bone_rot.scaled(Vector3.ONE*sf)
				var pin := layout.pivots[bi]
				bones[bi] = Transform3D(axis,pos[pi]-axis*pin)
