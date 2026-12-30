extends "res://scripts/characters/cloth/cloth_collision.gd"

# True momentum-conserving 240 Hz XPBD particle solver for layered hair strands,
# free sashes, capes/mantles, and multi-column open cloth sheets (twin swallowtails & bustle).
# Upgrades (P0+P1+P2):
# - True XPBD Lagrange multipliers (edge_lambda) for iteration-independent compliance
# - Exact shortest-arc parallel transport + temporal frame continuity (eliminates 179-deg twist flips!)
# - Continuous temporal-projected sheet tangent frames (eliminates 155-deg anti-flip pops!)
# - Sheet root rest-width stabilization (prevents 1.41x Panel-driven horizontal root stretching)
# - Area-based anisotropic sheet aerodynamics + cross-flow strand drag + spatial continuous wind waves
# - Hair <-> Swallowtail/Bustle & Left <-> Right Swallowtail control-particle self-collision
# - Conservative AABB capsule broadphase + per-substep bone goals/rotations
const Frames = preload("res://scripts/characters/cloth/cloth_frame_transport.gd")
var _transport := Frames.new()
const SUBSTEP_HZ := 240.0
const GRAVITY := Vector3(0.0,-9.81,0.0)
const STEP := 1.0/SUBSTEP_HZ
var _remainder := 0.0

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

# Transient parkour aerodynamic gust impulse (Bullet Jump vortex, Double Jump updraft, Landing bloom)
var gust_vel := Vector3.ZERO
var gust_bloom := 0.0
var _gust_timer := 0.0
var _gust_duration := 0.25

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

func apply_gust(local_vel_impulse: Vector3, radial_bloom: float, duration: float) -> void:
	gust_vel = local_vel_impulse
	gust_bloom = maxf(gust_bloom, radial_bloom)
	_gust_duration = maxf(0.08, duration)
	_gust_timer = _gust_duration

func has_active_gust() -> bool:
	return _gust_timer > 0.0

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
var warm := false
var prev_yaw := 0.0
var _smooth_vel := Vector3.ZERO
var _ground_speed := 0.0
var _smooth_acc := Vector3.ZERO
var _smooth_omega := 0.0
var _turb_t := 0.0

const Topology = preload("res://scripts/characters/cloth_topology.gd")
var _scales := PackedFloat32Array([1.,1.,1.])
var _rotations: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY,Basis.IDENTITY]
var _hair_roots := PackedInt32Array()
var _hair_bases := PackedInt32Array()
var _hair_rest := PackedVector3Array()
var _hair_dirs := PackedVector3Array()

func setup(plan: Layout) -> void:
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

	reset()

func reset() -> void:
	_remainder = 0.0
	sleep_mask = 0
	warm = false
	_has_prev_frames = false
	prev_yaw = 0.0
	_smooth_vel = Vector3.ZERO
	_smooth_acc = Vector3.ZERO
	_smooth_omega = 0.0
	_turb_t = 0.0
	gust_vel = Vector3.ZERO
	gust_bloom = 0.0
	_gust_timer = 0.0
	pos.fill(Vector3.ZERO)
	prev.fill(Vector3.ZERO)
	vel.fill(Vector3.ZERO)
	edge_lambda.fill(0.0)
	strand_prev_rot.fill(Basis.IDENTITY)
	sheet_prev_rot.fill(Basis.IDENTITY)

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

# Compatibility path for clients supplying one constant pose over dt.
func solve(dt: float,velocity: Vector3,yaw: float,body: Array[Transform3D],bones: Array[Transform3D],floor_up: Vector3,floor_dist: float,out_angles: PackedVector3Array,panel_pts:=PackedVector3Array()) -> void:
	_remainder += clampf(dt,0.0,0.1)
	while _remainder+1e-10>=STEP:
		_remainder = maxf(0.0,_remainder-STEP)
		solve_substep(velocity,yaw,body,bones,floor_up,floor_dist,out_angles,panel_pts)

func solve_substep(velocity: Vector3,yaw: float,body: Array[Transform3D],bones: Array[Transform3D],floor_up: Vector3,floor_dist: float,out_angles: PackedVector3Array,panel_pts: PackedVector3Array,world_wind := Vector3.ZERO) -> void:
	var count := pos.size()
	if count==0: return
	var dt := STEP
	_transport.carry(self,body)

	var local_target_vel := Basis(Vector3.UP,-yaw)*(velocity-world_wind)
	var speed := Vector2(velocity.x, velocity.z).length()
	for i in 3:
		_scales[i] = bones[i].basis.x.length()
		_rotations[i] = bones[i].basis.orthonormalized()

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

	var raw_omega := 0.0
	if not warm:
		for i in count:
			pos[i] = _goals[i]
			prev[i] = _goals[i]
			vel[i] = Vector3.ZERO
		prev_yaw = yaw
		_smooth_vel = local_target_vel
		_ground_speed = speed
		_smooth_acc = Vector3.ZERO
		_smooth_omega = 0.0
		warm = true
	else:
		var dyaw := angle_difference(prev_yaw,yaw)
		prev_yaw = yaw
		raw_omega = clampf(dyaw/dt,-10.0,10.0)

	# Build cached body capsule colliders + conservative AABBs per substep!
	var hip := (body[3].origin+body[9].origin)*0.5
	var neck := body[2].origin
	var chest_pos := body[1].origin
	var chest_fwd := -body[1].basis.z.normalized()
	var has_body := hip.distance_squared_to(neck)>0.01
	var head_c := body[2]*(Vector3(0.0,0.085,-0.01)*layout.head_scale)
	var head_r := 0.092*layout.head_scale
	if has_body:
		var spine_r := 0.118 if layout.small else (0.122 if layout.wide_drape else 0.139)
		var pad := 0.024
		_build_capsule(0,hip,neck,spine_r,spine_r*0.86,pad)
		_build_capsule(1,body[6].origin,body[7].origin,0.075,0.063,pad)
		_build_capsule(2,body[12].origin,body[13].origin,0.075,0.063,pad)
		_build_capsule(3,body[7].origin,body[8].origin,0.063,0.051,pad)
		_build_capsule(4,body[13].origin,body[14].origin,0.063,0.051,pad)
		_build_capsule(5,body[3].origin,body[4].origin,0.102,0.102*0.76,pad)
		_build_capsule(6,body[9].origin,body[10].origin,0.102,0.102*0.76,pad)
		_build_capsule(7,body[4].origin,body[5].origin,0.074,0.074*0.78,pad)
		_build_capsule(8,body[10].origin,body[11].origin,0.074,0.074*0.78,pad)

	# Precompute live Panel skirt envelope per substep for outer cape/ribbon inter-layer separation!
	var has_panel_env := (panel_pts.size()==Layout.COLUMNS*Layout.ROWS and not _outer_skirt_clear_idx.is_empty())
	var skirt_top := Vector3.ZERO
	var skirt_axis := Vector3.DOWN
	var skirt_len := 0.3
	var hip_inv_basis := body[0].basis.transposed()
	if has_panel_env:
		for r in Layout.ROWS:
			var ctr := Vector3.ZERO
			var base_r := r*Layout.COLUMNS
			for c in Layout.COLUMNS:
				ctr += panel_pts[base_r+c]
			ctr /= float(Layout.COLUMNS)
			_panel_ctr[r] = ctr
		skirt_top = _panel_ctr[0]
		var s_vec := _panel_ctr[Layout.ROWS-1]-skirt_top
		var s_raw_len := s_vec.length()
		skirt_len = maxf(0.08,s_raw_len)
		skirt_axis = (s_vec/s_raw_len) if s_raw_len>0.0001 else Vector3.DOWN
		for r in Layout.ROWS:
			var ctr := _panel_ctr[r]
			var base_r := r*Layout.COLUMNS
			for c in Layout.COLUMNS:
				_panel_rad[base_r+c] = (panel_pts[base_r+c]-ctr).slide(skirt_axis).length()

	var body_up := clampf(body[0].basis.y.dot(Vector3.UP),-1.0,1.0)
	var tilt_grav := smoothstep(0.95,0.12,body_up)

	var h := STEP
	var inv_h := 1.0/h
	var inv_h2 := inv_h*inv_h
	var iters := 3 # True XPBD Lagrange multipliers converge cleanly in 3 passes!
	var vel_alpha := 1.0-exp(-14.0*h)
	var acc_alpha := 1.0-exp(-12.0*h)

	# Pre-cache per-solve edge target lengths & scaled XPBD compliance ONCE!
	var n_edges := edge_a.size()
	for e in n_edges:
		_edge_target[e] = edge_len[e]*_scales[edge_base[e]]
		_edge_alpha[e] = edge_comp[e]*inv_h2

	for hc in _hair_roots.size():
		_hair_dirs[hc] = (_rotations[_hair_bases[hc]]*_hair_rest[hc]).normalized()

	# Advance parkour gust impulse smoothly on the 240 Hz substep clock
	var cur_gust_v := Vector3.ZERO
	var cur_bloom := 0.0
	if _gust_timer > 0.0:
		_gust_timer = maxf(0.0, _gust_timer - h)
		var gt_u := _gust_timer / maxf(0.01, _gust_duration)
		var env := sin(PI * clampf(1.0 - gt_u, 0.0, 1.0)) * gt_u
		cur_gust_v = gust_vel * env
		cur_bloom = gust_bloom * env

	var old_v := _smooth_vel
	_smooth_vel = _smooth_vel.lerp(local_target_vel,vel_alpha)
	_ground_speed = lerpf(_ground_speed,speed,vel_alpha)
	_smooth_omega = lerpf(_smooth_omega,raw_omega,vel_alpha)
	var raw_acc := ((_smooth_vel-old_v)*inv_h).limit_length(160.0)
	_smooth_acc = _smooth_acc.lerp(raw_acc,acc_alpha)
	var frame_acc := _smooth_acc.limit_length(62.0)
	var air_vel := -_smooth_vel + cur_gust_v
	var air_spd := air_vel.length()
	_turb_t += smoothstep(0.28,2.6,air_spd)*h*(2.2+smoothstep(0.0,15.0,air_spd)*7.8)
	var updraft := clampf(air_vel.y*0.72,0.0,10.8)
	# Landing shock bloom from rapid vertical arrest (hair & capes gracefully flare out on touchdown!)
	var land_shock := clampf((frame_acc.y - 6.0) * 0.045, 0.0, 0.55)
	var total_bloom := clampf(cur_bloom + land_shock, 0.0, 0.95)
	var pressure_gate := smoothstep(0.45,1.6,air_spd)
	var air_active := smoothstep(0.40,12.5,air_spd)
	# Subtle upright gravity drape when moving (0.0 when stationary -> preserves exact 0.0000 mm idle stillness!)
	var grav_eff := GRAVITY*maxf(tilt_grav, air_active*0.22)
	var flow_dir := (air_vel/air_spd) if air_spd>0.05 else Vector3.BACK
	var omega_vec := Vector3(0.0,_smooth_omega,0.0)
	# Tip-graded damping: silky low damping on moving tips (5.4-5.8), crisp settling damping near rest (10.4)
	var move_alive := maxf(air_active, smoothstep(0.4, 3.0, absf(_smooth_omega)))
	var hair_damp_root := exp(-10.2*h)
	var hair_damp_tip := exp(-lerpf(10.2, 5.4, move_alive)*h)
	var silk_damp_root := exp(-10.0*h)
	var silk_damp_tip := exp(-lerpf(10.0, 5.8, move_alive)*h)

	# Area-based anisotropic face aerodynamics for open cloth sheets (broadside billow vs edge-on slip!)
	_aero_extra.fill(Vector3.ZERO)
	if air_active>0.001 and not sheets.is_empty():
		for sh in sheets:
			var fp: int = sh.first_p
			var cols: int = sh.cols
			var rows: int = sh.rows
			for r in rows-1:
				for c in cols-1:
					var i00 := fp+r*cols+c
					var i01 := i00+1
					var i10 := i00+cols
					var i11 := i10+1
					# Half the crossed diagonals equals the sum of both oriented triangle areas.
					var fn_raw := (pos[i11]-pos[i00]).cross(pos[i01]-pos[i10])*0.5
					var area := fn_raw.length()
					if area<0.0001: continue
					var fn := fn_raw/area
					var vc := (vel[i00]+vel[i01]+vel[i10]+vel[i11])*0.25
					var v_rel := air_vel-vc
					var vn := v_rel.dot(fn)
					# Normal pressure force proportional to face area & |vn|*vn (richer silky cape/coat billowing!)
					var load_ratio := vn*absf(vn)*area
					var f_norm := fn*(25.0*load_ratio/sqrt(1.0+load_ratio*load_ratio))*pressure_gate
					var q_acc := f_norm*0.25
					_aero_extra[i00] += q_acc
					_aero_extra[i01] += q_acc
					_aero_extra[i10] += q_acc
					_aero_extra[i11] += q_acc

	# 1. Pin roots & integrate free particles under inertia + gravity + anisotropic aero + independent strand waves
	for i in count:
		if (sleep_mask & (1 << group_tag[i]))!=0: continue
		if _effective_inv_mass[i]<=0.0:
			var gp := _goals[i]
			prev[i] = gp
			pos[i] = gp
			vel[i] = Vector3.ZERO
			continue
		prev[i] = pos[i]
		var v := vel[i]
		var tf := tip_factor[i]
		var rel_v := air_vel-v
		var rel_spd := rel_v.length()
		# Sheets blend lower isotropic skin-friction with face-normal pressure; strands use full drag
		var gt := group_tag[i]
		var iso_mul := 0.72 if (gt==2 or gt==3 or gt==4 or gt==6 or gt==7) else 1.0
		var aero := (rel_v*(drag_coef[i]*iso_mul*(0.52+0.085*minf(rel_spd,18.0)))).limit_length(44.0)+_aero_extra[i]
		# 2-octave wind-aligned Strouhal vortex shedding with per-strand phase_seed -> independent silky hair locks!
		if air_active>0.001:
			var f_amp := air_active*(1.65 + 1.25*tf)
			var rp := rest_local[i]
			var down_stream := (pos[i]-hip).dot(flow_dir)*5.8
			var sp_phase := down_stream + phase_seed[i] + rp.x*4.4 - rp.y*2.6
			var hi_phase := sp_phase*1.85 - _turb_t*2.45
			aero += Vector3(
				(sin(_turb_t*1.42-sp_phase) + 0.36*sin(hi_phase))*f_amp,
				(cos(_turb_t*1.84-sp_phase*0.85) + 0.30*cos(hi_phase*0.9))*f_amp*0.58,
				(sin(_turb_t*1.08-sp_phase*1.18) + 0.28*sin(hi_phase*1.1))*f_amp*0.52
			)
		# Radial landing / Bullet-Jump bloom pushes hair & hems gently outward-upward!
		var rel_p := pos[i]-hip
		var bloom_acc := Vector3.ZERO
		if total_bloom > 0.001 and tf > 0.05:
			var rad_xz := Vector3(rel_p.x, 0.0, rel_p.z)
			var rad_dir := rad_xz.normalized() if rad_xz.length_squared() > 0.0004 else Vector3.BACK
			bloom_acc = (rad_dir * 12.0 + Vector3.UP * 7.5) * (total_bloom * tf)
		var turn_acc := Vector3.ZERO
		if absf(_smooth_omega)>0.01:
			var w_x_p := omega_vec.cross(rel_p)
			turn_acc = (-omega_vec.cross(w_x_p)*0.72-omega_vec.cross(v)*0.72).limit_length(26.0)
		var st := shape_stiff[i]*lerpf(1.0,0.34,air_active)*lerpf(1.0,0.24,tilt_grav)
		var spring_acc := Vector3.ZERO
		if st>0.0001:
			spring_acc = ((_goals[i]-pos[i])*(st*1080.0)).limit_length(82.0)
		var inertia_w := 0.16 + 0.22 * tf
		var acc := grav_eff+Vector3(0.0,updraft*1.05,0.0)+aero+bloom_acc-frame_acc*inertia_w+turn_acc+spring_acc
		v = (v+acc*h).limit_length(11.0)
		pos[i] += v*h

	# 2. True XPBD Constraint Projection with Lagrange Multipliers (zero lambda each substep!)
	_contact.fill(Vector3.ZERO)
	_pressure.fill(0.0)
	edge_lambda.fill(0.0)
	for pass_i in iters:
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

		for i in count:
			if _effective_inv_mass[i]>0.0: _project_body(i,floor_up,floor_dist,has_body,head_c,head_r,chest_pos,chest_fwd)

		# Live Panel skirt <-> outer cape/ribbon inter-layer separation + Hair/TailCoat self-collision
		if pass_i==iters-2 and has_body:
			if has_panel_env:
				_solve_skirt_separation(skirt_top,skirt_axis,skirt_len,hip_inv_basis,floor_up,floor_dist)
			_solve_self_collision(floor_up,floor_dist)
			# Use actor motion so a tailwind cannot disable contact during a run.
			var motion := maxf(smoothstep(1.5,3.5,_ground_speed),smoothstep(1.5,3.5,absf(_smooth_omega)))
			_separate_hair(sheets, floor_up, floor_dist, motion)

	# Guard-rail: clamp any extreme post-collision sheet warp/weft strain cleanly without touching normal flow
	if not sheets.is_empty():
		# Long costumes may need additional contact projections during a roll.
		# Stop as soon as every structural edge is within tolerance.
		for sweep in (12 if layout.slots.has("Sleeve") else 6):
			_dirty.fill(0)
			if not _limit_strain(floor_up,floor_dist): break
			for i in count:
				if _dirty[i]==0: continue
				_limited[i] = pos[i]
				_project_body(i,floor_up,floor_dist,has_body,head_c,head_r,chest_pos,chest_fwd,false)
			if has_panel_env and has_body:
				_solve_skirt_separation(skirt_top,skirt_axis,skirt_len,hip_inv_basis,floor_up,floor_dist,true)
			# Conflicting body/skirt contacts must not tear a short edge back open.
			for i in count:
				if _dirty[i]==0: continue
				var push := pos[i]-_limited[i]
				var applied := push.limit_length(_margin[i])
				pos[i] = _limited[i]+applied
				_record_contact(i,applied)

	# 3. Update XPBD velocities with tip-graded silky damping + thresholded Rayleigh axial damping (zero idle creep!)
	for i in count:
		if _effective_inv_mass[i]<=0.0: continue
		var gt := group_tag[i]
		var tf := tip_factor[i]
		var damp := lerpf(silk_damp_root, silk_damp_tip, tf) if (gt>=2 and gt<=7) else lerpf(hair_damp_root, hair_damp_tip, tf)
		if gt == 7:
			damp *= exp(-12.0 * h * (1.0 - move_alive))
		vel[i] = ((pos[i]-prev[i])*inv_h*damp).limit_length(10.5)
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

	Frames.write(self,bones,floor_up,floor_dist,out_angles)
	_has_prev_frames = true
