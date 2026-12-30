extends RefCounted

# Position-based cloth on a periodic grid. Only the bone palette is updated
# during play. Both visible layers use bilinear weights on the same cells.
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const N := Layout.COLUMNS
const SIZE := Layout.COLUMNS*Layout.ROWS
var profile: Layout
var point := PackedVector3Array()
var rate := PackedVector3Array()
var previous := PackedVector3Array()
var goal := PackedVector3Array()
var _follow_rows := PackedFloat64Array([0.,0.,0.,0.])
var target: Array[Transform3D] = []
var neighbors := PackedInt32Array()
var distances := PackedFloat32Array()
var blend := PackedVector2Array()
var drape_arc := PackedVector3Array()
var radial := PackedVector3Array()
var lift_weight := PackedVector2Array()
var frames := PackedInt32Array()
var rest_inv: Array[Basis] = []
var rest_n: Array[Vector3] = []
var prev_rot: Array[Basis] = []
var has_prev_rot := false
var bend_a := PackedInt32Array()
var bend_b := PackedInt32Array()
var bend_len := PackedFloat32Array()
var warm := false
var last_hip := Transform3D.IDENTITY
var old_goal := PackedVector3Array()
var smooth_wind := Vector3.ZERO
var smooth_turn := 0.0
var smooth_bloom := 0.0
var stride := 0.0

func setup(plan: Layout) -> void:
	profile = plan
	point.clear(); previous.clear(); rate.clear(); goal.clear(); target.clear()
	neighbors.clear(); distances.clear(); blend.clear(); drape_arc.clear()
	radial.clear(); lift_weight.clear(); frames.clear()
	old_goal.resize(SIZE)
	rest_inv.clear(); rest_n.clear(); prev_rot.clear()
	bend_a.clear(); bend_b.clear(); bend_len.clear()
	prev_rot.resize(SIZE)
	prev_rot.fill(Basis.IDENTITY)
	has_prev_rot = false
	warm = false
	smooth_wind = Vector3.ZERO
	smooth_turn = 0.0
	smooth_bloom = 0.0
	for a in SIZE:
		var p := plan.pivots[plan.grid+a]
		point.append(Vector3.ZERO)
		previous.append(Vector3.ZERO)
		rate.append(Vector3.ZERO)
		goal.append(Vector3.ZERO)
		target.append(Transform3D.IDENTITY)
		var f := a%N*TAU/N
		if a<N: radial.append(Vector3(sin(f),0,cos(f)))
		var t := Vector2(smoothstep(-0.86,0.86,sin(f)),0.5+0.5*cos(f))
		blend.append(t)
		lift_weight.append(Vector2(minf(t.x*2.0,1.0),minf((1.0-t.x)*2.0,1.0))*t.y)
		# Sectors beside each thigh fan around it. Leave the centre and
		# the train free, so two raised knees do not pull the same point.
		var angle := (minf(f,TAU-f)-0.52)*1.66
		var influence := smoothstep(-0.45,0.25,cos(f))*(1.0-smoothstep(0.67,0.99,cos(f)))
		drape_arc.append(Vector3(sin(angle),cos(angle),influence))
		if a>=N:
			var b := a-a%N+(a+1)%N
			for other: int in [a-N,b,b-N]:
				neighbors.append(a)
				neighbors.append(other)
				distances.append(p.distance_to(plan.pivots[plan.grid+other])*plan.scale)
		if a>=2*N:
			# Row-skip meridional bending constraint (row 0<->2, row 1<->3) for lush silk S-curves
			bend_a.append(a)
			bend_b.append(a-2*N)
			bend_len.append(p.distance_to(plan.pivots[plan.grid+a-2*N])*plan.scale)
	# Precompute rest neighborhood tangent frame per grid node for live basis reconstruction!
	for a in SIZE:
		var row := a/N
		var col := a%N
		var c_prev := row*N+(col+N-1)%N
		var c_next := row*N+(col+1)%N
		var r_prev := maxi(0,row-1)*N+col
		var r_next := mini(Layout.ROWS-1,row+1)*N+col
		var u := (Layout.TURN*plan.pivots[plan.grid+c_next]-Layout.TURN*plan.pivots[plan.grid+c_prev]).normalized()
		var v := (Layout.TURN*plan.pivots[plan.grid+r_next]-Layout.TURN*plan.pivots[plan.grid+r_prev]).normalized()
		if u.is_zero_approx(): u = Vector3.RIGHT
		if v.is_zero_approx(): v = Vector3.DOWN
		var n := v.cross(u).normalized()
		if n.is_zero_approx(): n = Vector3.BACK
		u = n.cross(v).normalized()
		rest_inv.append(Basis(u,v,n).transposed())
		rest_n.append(n)
	for name in ["Back1","Back0","Front1","Front0"]:
		frames.append(plan.slots[name])

func reset() -> void:
	warm = false
	rate.fill(Vector3.ZERO)
	previous.fill(Vector3.ZERO)
	has_prev_rot = false
	smooth_wind = Vector3.ZERO
	smooth_turn = 0.0
	smooth_bloom = 0.0
	last_hip = Transform3D.IDENTITY
	prev_rot.fill(Basis.IDENTITY)

func _guide(bones: Array[Transform3D],row: int,start: int) -> Transform3D:
	if row==1: return bones[start].interpolate_with(bones[start+1],0.43)
	return bones[start+1]

# Resolve a tapered leg capsule on the same support plane as the cloth.
# When the shortest push points into the ground, use the circular slice
# through the pinned point instead of repeatedly pushing it underground.
func _surface(p: Vector3,at: Vector3,axis: Vector3,inverse: float,radius: float,drop: float,up: Vector3,plane: float) -> Vector3:
	var t := clampf((p-at).dot(axis)*inverse,0.0,1.0)
	var radial := p-(at+t*axis)
	var size := radius-drop*t
	var squared := radial.length_squared()
	if squared>=size*size: return p
	if squared>0.00000001:
		var push := radial*(size/sqrt(squared)-1.0)
		if up.dot(p+push)>=plane: return p+push
	var vertical := up.dot(radial)
	var lateral := radial-up*vertical
	var length := lateral.length()
	var dir := lateral/length if length>0.0001 else up.cross(axis).normalized()
	if dir.is_zero_approx():
		dir = up.cross(Vector3.RIGHT if absf(up.x)<0.8 else Vector3.BACK).normalized()
	return p+dir*(sqrt(maxf(0.0,size*size-vertical*vertical))-length)

# Radial projection alone can flip a panel to the underside of a
# fast-moving knee. Keep front-facing sectors on their sewn side.
func _lift(p: Vector3,hip: Vector3,axis: Vector3,forward: Vector3,weight: float) -> Vector3:
	if weight<0.001: return p
	var d := p-hip
	var along := d.dot(axis)
	var lateral := d.dot(axis.cross(forward))
	var separation := 0.111-clampf(along,0.0,0.44)*0.052
	var coverage := 1.0-smoothstep(0.07,0.174,absf(lateral))
	coverage *= smoothstep(-0.06,0.11,along)*(1.0-smoothstep(0.387,0.49,along))
	return p+forward*(weight*coverage*clampf(separation-d.dot(forward),0.0,0.059))

# Set the desired seam path before enforcing lengths. For a folded knee
# the straight interpolation between front and back can run through the
# thigh, pulling adjacent control points onto opposite sides of the leg.
func _drape(p: Vector3,hip: Vector3,axis: Vector3,normal: Vector3,w: float) -> Vector3:
	var d := p-hip
	var along := d.dot(axis)
	var span := clampf(along,0.0,0.42)
	var reach := w*0.84*smoothstep(-0.05,0.11,along)
	var rest := hip+axis*span+normal*(0.127-0.04*span)
	return p.lerp(rest,reach)

func solve(dt: float,body: Array[Transform3D],bones: Array[Transform3D],up: Vector3,ground: float,wind:=Vector3.ZERO,turn_rate:=0.0,phase:=0.0,bloom:=0.0) -> void:
	var base := profile.grid
	var left := body[3].origin
	var right := body[9].origin
	var left_knee := body[4].origin
	var right_knee := body[10].origin
	var thigh_l := left_knee-left
	var thigh_r := right_knee-right
	var shin_l := body[5].origin-left_knee
	var shin_r := body[11].origin-right_knee
	var inv_l := 1.0/maxf(0.0001,thigh_l.length_squared())
	var inv_r := 1.0/maxf(0.0001,thigh_r.length_squared())
	var lower_l := 1.0/maxf(0.0001,shin_l.length_squared())
	var lower_r := 1.0/maxf(0.0001,shin_r.length_squared())
	var thigh_r0 := 0.108
	var thigh_drop := 0.024
	var shin_r0 := 0.078
	var shin_drop := 0.018
	var shin_range_l := pow(shin_l.length()+shin_r0,2)
	var shin_range_r := pow(shin_r.length()+shin_r0,2)
	var plane := ground+0.033
	var forward := -body[0].basis.z
	var down := -body[0].basis.y
	var axis_l := left.direction_to(left_knee)
	var axis_r := right.direction_to(right_knee)
	# A just-bound pose can still have coincident joints.
	if axis_l.is_zero_approx(): axis_l = down
	if axis_r.is_zero_approx(): axis_r = down
	var side_l := -body[0].basis.x.slide(axis_l).normalized()
	var side_r := body[0].basis.x.slide(axis_r).normalized()
	var lift_l := axis_l.cross(side_l)
	var lift_r := side_r.cross(axis_r)
	var reach_l := smoothstep(0.12,0.64,axis_l.dot(forward))
	var reach_r := smoothstep(0.12,0.64,axis_r.dot(forward))
	# A tight roll puts the calf between the thigh and the upper hem.
	# Support the sewn side of that fold before radial contact can pull
	# two neighbours to opposite sides of the shin.
	var calf_l := shin_l.normalized()
	var calf_r := shin_r.normalized()
	# A reset can also collapse the shin while the rig is being bound.
	if calf_l.is_zero_approx(): calf_l = axis_l
	if calf_r.is_zero_approx(): calf_r = axis_r
	var fold_l := smoothstep(0.60,0.92,-calf_l.dot(axis_l))*smoothstep(0.32,0.75,-axis_l.dot(down))
	var fold_r := smoothstep(0.60,0.92,-calf_r.dot(axis_r))*smoothstep(0.32,0.75,-axis_r.dot(down))
	var ridge_l := (-down).slide(calf_l).normalized()
	var ridge_r := (-down).slide(calf_r).normalized()
	# Transport the grid with the hip. Only deforming cloth should
	# contribute to spring velocity during a quick somersault.
	var transport := body[0]*last_hip.inverse()
	last_hip = body[0]
	var steps := clampi(ceili(dt*119.99),1,12)
	var h := dt/steps
	# Cap repeated midpoint corrections on a long render frame. The
	# endpoint constraints below remain hard at every substep.
	var max_arc := 0.031/sqrt(maxf(1.0,dt*120.0))
	var short_skirt := (not profile.wide_drape and not profile.small and (profile.panel_top-profile.panel_bottom)<0.32)
	# Scale the stiffness for partial 120 Hz steps. Two free ends each
	# receive half of the same extension correction as one sewn end.
	var iterations := 1 if (h<0.005 and not short_skirt) else 2
	var ratio := h*240.0/iterations
	var pinned := 1.0-pow(0.35,ratio)
	var loose := (1.0-pow(0.29,ratio))*0.5
	var rim := (1.0-pow(0.045,ratio))*0.5
	var drag := exp(-11.2*h)
	# Smoothly filter aerodynamic wind/turn so sudden jump/land velocity steps swell
	# organically without single-frame stretching pops or high-FPS divergence.
	if not warm:
		smooth_wind = Vector3.ZERO
		smooth_turn = 0.0
		smooth_bloom = 0.0
		stride = 0.0
	var aero_blend := 1.0-exp(-10.5*dt)
	# Give the lining space during long strides, independent of wind.
	# Ease out through the passing pose when both knees briefly line up.
	var split := smoothstep(0.14,0.58,1.0-axis_l.dot(axis_r))
	stride = lerpf(stride,split,1.0-exp(-dt*(32.0 if split>stride else 4.0)))
	# Yield to slide and tuck constraints as the hips drop or both knees rise.
	var standing := smoothstep(0.40,0.72,up.dot(body[0].origin)-ground)
	var support := smoothstep(0.35,0.80,maxf(axis_l.dot(down),axis_r.dot(down)))
	var clearance := stride*standing*support*(1.0-maxf(fold_l,fold_r))
	smooth_wind = smooth_wind.lerp(wind,aero_blend)
	smooth_turn = lerpf(smooth_turn,turn_rate,aero_blend)
	smooth_bloom = lerpf(smooth_bloom,clampf(bloom,0.0,1.0),aero_blend)
	var wind_gate := smoothstep(0.35,4.2,smooth_wind.length())
	var air_spd := smoothstep(0.0,14.5,smooth_wind.length())
	var updraft := clampf(-smooth_wind.y*0.032,0.0,0.40)
	var swirl := clampf(smooth_turn,-6.0,6.0)
	var drape_boost := 1.72 if profile.wide_drape else (1.15 if short_skirt else (1.34 if profile.small else 1.08))
	var flow_h := Vector3(-smooth_wind.x,0.0,-smooth_wind.z)
	var wind_drift := flow_h.limit_length(16.0)*0.0054
	var flow_h_len := flow_h.length()
	var flow_h_dir := (flow_h/flow_h_len) if flow_h_len>0.2 else Vector3.BACK
	# Interpolate the authored leg lifts around the ring. Their spring
	# angles also drive the fabric normals and the offset of the outer shell.
	# The first ring is sewn directly to the belt. It never needs the
	# three frame interpolations per free grid node.
	for i in N:
		target[i] = bones[0]
		point[i] = bones[0]*profile.pivots[base+i]
	for row in range(1,Layout.ROWS):
		var back_r := _guide(bones,row,frames[0])
		var back_l := _guide(bones,row,frames[1])
		var front_r := _guide(bones,row,frames[2])
		var front_l := _guide(bones,row,frames[3])
		var row_f := float(row)/(Layout.ROWS-1.0)
		var row_f2 := row_f*row_f*drape_boost
		for j in N:
			var i := row*N+j
			var t := blend[i]
			var front := front_r
			var back := back_r
			if t.x>=1.0:
				front = front_l
				back = back_l
			elif t.x>0.0:
				front = front_r.interpolate_with(front_l,t.x)
				back = back_r.interpolate_with(back_l,t.x)
			target[i] = back.interpolate_with(front,t.y)
			var pin := profile.pivots[base+i]
			var wanted := (back*pin).lerp(front*pin,t.y)
			# Real aerodynamic drift, updraft billowing & centrifugal turn flare (zero robotic idle sine loops!)
			var slide_calm := 1.0-0.84*maxf(reach_l,reach_r)
			var out_rad := (body[0].basis*radial[j]).normalized()
			var tan_dir := out_rad.cross(up).normalized()
			var flow_proj := (out_rad.dot(flow_h_dir)*2.2-row*1.15)
			var ripple := (sin(phase-j*0.7854+flow_proj)+0.40*sin(phase*1.95+j*1.178-row*2.1))*wind_gate
			var aero_ripple := (0.022*air_spd+0.018*updraft)*row_f2*ripple*slide_calm
			var bloom_flare := smooth_bloom * 0.036 * row_f2 * slide_calm
			wanted += out_rad*(aero_ripple+bloom_flare+(updraft*0.098+absf(swirl)*0.016)*row_f2*slide_calm)
			wanted += up*((updraft*0.102+bloom_flare*0.42)*row_f2*slide_calm)
			wanted += tan_dir*(swirl*0.018*row_f2*slide_calm)
			wanted += wind_drift*(row_f2*(0.30+0.70*(1.0-t.y))*slide_calm)
			var arc := drape_arc[i]
			if arc.z>0.0:
				var raised_l := reach_l*arc.z*minf(t.x*2.0,1.0)
				var raised_r := reach_r*arc.z*minf((1.0-t.x)*2.0,1.0)
				if raised_l>0.0: wanted = _drape(wanted,left,axis_l,lift_l*arc.y+side_l*arc.x,raised_l)
				if raised_r>0.0: wanted = _drape(wanted,right,axis_r,lift_r*arc.y+side_r*arc.x,raised_r)
			# The leading edge must clear the raised knee as a continuous
			# band, including the centre sector shared by both legs.
			if fold_l+fold_r>0.0 and t.y>0.48:
				var weight := smoothstep(0.48,0.89,t.y)
				var l := maxf(0.0,0.136-(wanted-left).dot(lift_l))
				var r := maxf(0.0,0.136-(wanted-right).dot(lift_r))
				wanted += (lift_l*l*fold_l*t.x+lift_r*r*fold_r*(1.0-t.x))*weight
			# Layout.TURN reverses the horizontal rest radii in hip space.
			# Offset the free guides before constraints, preserving the folds.
			wanted -= out_rad*(clearance*0.025)
			if not warm:
				point[i] = wanted
				rate[i] = Vector3.ZERO
				old_goal[i] = wanted
			else:
				if steps>1: old_goal[i] = transport*goal[i]
				point[i] = transport*point[i]
				rate[i] = transport.basis*rate[i]
			goal[i] = wanted
	warm = true
	# Adaptive silhouette follow: lush silky drape in upright sprint/air/glide,
	# firm knee-wrap tracking during low slides & tucked rolls so zero shin crossings occur!
	var tuck := clampf(maxf(maxf(fold_l,fold_r),maxf(reach_l,reach_r)*0.78),0.0,1.0)
	_follow_rows[1] = 1.0-exp(-lerpf(55.0,82.0,tuck)*h)
	_follow_rows[2] = 1.0-exp(-lerpf(37.0,58.0,tuck)*h)
	_follow_rows[3] = 1.0-exp(-lerpf(26.0,42.0,tuck)*h)
	# Release row-skip bending chord smoothly during knee wraps so it never pulls row 3 across a bent leg
	var bend_pull := (1.0-pow(0.86,ratio))*0.5*(1.0-tuck)
	for step in steps:
		var fraction := (step+1.0)/steps
		for i in range(N,SIZE):
			var before := point[i]
			var predicted := before+rate[i]*h
			var guide := goal[i] if step==steps-1 else old_goal[i].lerp(goal[i],fraction)
			var row_idx := i/N
			var p := predicted.lerp(guide,_follow_rows[row_idx])
			# An interrupted roll must never leave the hem in the previous pose.
			p = guide+(p-guide).limit_length(.215)
			previous[i] = before
			point[i] = p
		for iteration in iterations:
			# Warp, weft, and bias. Keep gentle folds under compression,
			# with a firmer limit on extensions across neighboring columns.
			for index in distances.size():
				var a := neighbors[index*2]
				var b := neighbors[index*2+1]
				var d := point[b]-point[a]
				var r := distances[index]
				var length := maxf(0.00001,d.length())
				var gap := length-clampf(length,0.84*r,1.07*r)
				# Every third constraint is a short ring edge.
				var pull := rim if index%3==1 else (pinned if b<N else loose)
				var push := d*(gap/length*pull)
				point[a] += push
				if b>=N: point[b] -= push
			# Soft row-skip bending constraints prevent sharp accordion zig-zags
			for bi in bend_len.size():
				var a := bend_a[bi]
				var b := bend_b[bi]
				var d := point[b]-point[a]
				var r := bend_len[bi]
				var length := maxf(0.00001,d.length())
				var gap := length-clampf(length,0.88*r,1.06*r)
				if absf(gap)>0.0001:
					var push := d*(gap/length*bend_pull)
					point[a] += push
					if b>=N: point[b] -= push
			for i in range(N,SIZE):
				var w := lift_weight[i]
				var p := point[i]
				if w.x*reach_l>0.0:
					p = _lift(p,left,axis_l,lift_l,reach_l*w.x)
				if w.y*reach_r>0.0:
					p = _lift(p,right,axis_r,lift_r,reach_r*w.y)
				if fold_l>0.0 or fold_r>0.0:
					# Less support at the free edge leaves it room to swing.
					var weight := 0.27 if i>=SIZE-N else 0.68
					if w.x*fold_l>0.0:
						p = _lift(p,left_knee,calf_l,ridge_l,fold_l*weight*w.x)
					if w.y*fold_r>0.0:
						p = _lift(p,right_knee,calf_r,ridge_r,fold_r*weight*w.y)
				point[i] = p
			# Spread excess tension around each ring after knee lift,
			# before the hard capsule and ground limits are applied.
			for index in range(1,distances.size(),3):
				var a := neighbors[index*2]
				var b := neighbors[index*2+1]
				var span := point[a]-point[b]
				var limit := 1.22*distances[index]
				if span.length_squared()>limit*limit:
					var shift := span*(0.5-0.5*limit/span.length())
					point[a] -= shift
					point[b] += shift
				# Two clear endpoints may still straddle the calf. Translate
				# both by the same amount so the edge keeps its new length.
				var mid := (point[a]+point[b])*0.5
				var centre := mid
				if mid.distance_squared_to(left_knee)<shin_range_l:
					centre = _surface(centre,left_knee,shin_l,lower_l,shin_r0,shin_drop,up,plane)
				if mid.distance_squared_to(right_knee)<shin_range_r:
					centre = _surface(centre,right_knee,shin_r,lower_r,shin_r0,shin_drop,up,plane)
				centre = _surface(centre,left,thigh_l,inv_l,thigh_r0,thigh_drop,up,plane)
				centre = _surface(centre,right,thigh_r,inv_r,thigh_r0,thigh_drop,up,plane)
				if centre!=mid:
					var move := (centre-mid).limit_length(max_arc)
					point[a] += move
					point[b] += move
			for i in range(N,SIZE):
				var p := point[i]
				var d := plane-up.dot(p)
				if d>0.0: p += up*d
				# The calf and thigh overlap when the knee folds. Revisit
				# only points which moved more than the contact tolerance.
				for pass_index in 4:
					var contact := p
					if p.distance_squared_to(left_knee)<shin_range_l:
						p = _surface(p,left_knee,shin_l,lower_l,shin_r0,shin_drop,up,plane)
					if p.distance_squared_to(right_knee)<shin_range_r:
						p = _surface(p,right_knee,shin_r,lower_r,shin_r0,shin_drop,up,plane)
					p = _surface(p,left,thigh_l,inv_l,thigh_r0,thigh_drop,up,plane)
					p = _surface(p,right,thigh_r,inv_r,thigh_r0,thigh_drop,up,plane)
					if p.distance_squared_to(contact)<0.000003: break
				point[i] = p
		for i in range(N,SIZE):
			rate[i] = ((point[i]-previous[i])/h*drag).limit_length(3.9)
	# In a deep fold, tilt the belt frame to carry the layer thickness
	# with the fabric. Keep the original waist shape when upright.
	# Skeleton3D decomposes each bone into rotation and scale, so a shear
	# would drift off its pin when the pose is applied to the mesh.
	var bend := smoothstep(0.78,0.20,minf(axis_l.dot(down),axis_r.dot(down)))
	for i in N:
		var m := bones[0]
		if bend<=0.0:
			bones[base+i] = m
			continue
		var facing := (m.basis*radial[i]).normalized()
		var rise := point[i]-point[i+N]
		var cross_section := rise.cross(facing.cross(-down))
		var normal := cross_section.normalized()
		var weight := bend*0.62*smoothstep(-0.75,0.05,normal.dot(facing))
		weight *= smoothstep(0.0001,0.0025,cross_section.length_squared())
		var direction := facing.lerp(normal,weight).normalized()
		m.basis = Basis(Quaternion(facing,direction))*m.basis
		m.origin = point[i]-m.basis*profile.pivots[base+i]
		bones[base+i] = m
	# Reconstruct live orthonormal rotation basis at every free cloth node from deformed
	# neighborhood tangents with hip-transported temporal reference + smooth fold slew (ZERO pops!).
	var rot_slew := 1.0-exp(-55.0*dt)
	for i in range(N,SIZE):
		var row := i/N
		var col := i%N
		var c_prev := row*N+(col+N-1)%N
		var c_next := row*N+(col+1)%N
		var r_prev := (row-1)*N+col
		var r_next := mini(Layout.ROWS-1,row+1)*N+col
		var u_raw := point[c_next]-point[c_prev]
		var v_raw := point[r_next]-point[r_prev]
		var u_len := u_raw.length()
		var v_len := v_raw.length()
		var fallback_rot := target[i].basis.orthonormalized()*Layout.TURN.transposed()
		var ref_rot := (transport.basis*prev_rot[i]).orthonormalized() if has_prev_rot else fallback_rot
		var rot := fallback_rot
		if u_len>0.0001 and v_len>0.0001:
			var u := u_raw/u_len
			var v := v_raw/v_len
			var n_cross := v.cross(u)
			var cross_len := n_cross.length()
			# Project hip-transported temporal reference normal cleanly orthogonal to live tangent v!
			var rn_base := (ref_rot*rest_n[i]).slide(v)
			if rn_base.length_squared()<0.0001:
				rn_base = (fallback_rot*rest_n[i]).slide(v)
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
				rot = (Basis(u_orth,v,n)*rest_inv[i]).orthonormalized()
		if has_prev_rot:
			var q_ref := ref_rot.get_rotation_quaternion()
			var q_live := rot.get_rotation_quaternion()
			if q_ref.dot(q_live)<0.0: q_live = -q_live
			rot = Basis(q_ref.slerp(q_live,rot_slew)).orthonormalized()
		prev_rot[i] = rot
		var m_basis := (rot*Layout.TURN).scaled(Vector3.ONE*profile.scale)
		bones[base+i] = Transform3D(m_basis,point[i]-m_basis*profile.pivots[base+i])
	has_prev_rot = true
