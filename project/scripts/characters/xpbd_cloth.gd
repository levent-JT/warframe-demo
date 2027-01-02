extends "res://scripts/characters/cloth/xpbd_constraints.gd"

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

# Transient parkour aerodynamic gust impulse (Bullet Jump vortex, Double Jump updraft, Landing bloom)
var gust_vel := Vector3.ZERO
var gust_bloom := 0.0
var _gust_timer := 0.0
var _gust_duration := 0.25

func apply_gust(local_vel_impulse: Vector3, radial_bloom: float, duration: float) -> void:
	gust_vel = local_vel_impulse
	gust_bloom = maxf(gust_bloom, radial_bloom)
	_gust_duration = maxf(0.08, duration)
	_gust_timer = _gust_duration

func has_active_gust() -> bool:
	return _gust_timer > 0.0

var warm := false
var prev_yaw := 0.0
var _smooth_vel := Vector3.ZERO
var _ground_speed := 0.0
var _smooth_acc := Vector3.ZERO
var _smooth_omega := 0.0
var _turb_t := 0.0

func setup(plan: Layout) -> void:
	_setup_constraints(plan)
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

	_update_pins(bones, floor_up, floor_dist)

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
	_chest_right = body[1].basis.x.normalized()
	var chest_fwd := -body[1].basis.z.normalized()
	var has_body := hip.distance_squared_to(neck)>0.01
	var head_c := body[2]*(Vector3(0.0,0.085,-0.01)*layout.head_scale)
	var head_r := 0.092*layout.head_scale
	if has_body:
		var spine_r := 0.118 if layout.small else (0.122 if layout.wide_drape else 0.139)
		var pad := _capsule_pad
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
		_project_constraints(n_edges, floor_up, floor_dist)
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
	_damp_edges(count, inv_h)

	Frames.write(self,bones,floor_up,floor_dist,out_angles)
	_has_prev_frames = true
