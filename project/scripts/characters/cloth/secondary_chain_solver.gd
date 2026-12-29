extends RefCounted

const Layout = preload("res://scripts/characters/avatar_layout.gd")

static func solve(state, dt: float, body: Array[Transform3D], bones: Array[Transform3D],
		floor_up: Vector3, floor_dist: float, wind: Vector3, impulse: Vector3,
		air_speed: float, motion_gate: float) -> void:
	var layout: Layout = state.layout
	var angles: PackedVector3Array = state.angles
	var rates: PackedVector3Array = state.rates
	var lifts: PackedVector3Array = state.lifts
	var bends: Array[Quaternion] = state.bends
	var lag: PackedVector3Array = state.lag
	var turn: float = state.turn
	var wind_phase: float = state.wind_phase
	var slice := dt

	# Guide chains ONLY (FRINGE bangs + HEM skirt guides); HAIR/SASH/MANTLE are solved by XPBD below.
	for link in layout.chains:
		var kind: int = link.kind
		if kind!=Layout.FRINGE and kind!=Layout.HEM:
			continue
		var first: int = link.first
		var count: int = link.count
		var base: int = link.base
		var side: float = link.side
		var root := body[base].basis
		var scale_factor := layout.scale*layout.head_scale if base==2 else layout.scale
		var swing := root.inverse()*(wind+impulse*0.075)
		var down := root.inverse()*Vector3.DOWN
		var invert := smoothstep(-0.08,0.72,down.y)
		var bias := clampf(-down.z,-0.74,0.74)
		var side_grav := clampf(down.x,-0.62,0.62)
		var updraft := clampf(-wind.y*0.044,0.0,0.58)
		var land_bloom := clampf(impulse.y*0.012,-0.16,0.24)
		var streaming := clampf(-swing.z*0.048+updraft+land_bloom,-0.18,1.02)
		var lateral := clampf(-swing.x*0.032-turn*0.068+side_grav*0.34,-0.62,0.62)
		var pitch := -streaming+0.48*bias-invert*0.35
		var twist := -turn*0.042
		var gain := 1.0
		var wn := 28.0
		var zeta_root := 0.94
		var zeta_tip := 0.82
		var spread := 0.0
		var lift := Vector3.ZERO
		if kind==Layout.FRINGE:
			gain = 0.28
			wn = 25.0
			zeta_root = 0.92
			zeta_tip = 0.78
		else:
			var thigh := 3 if side<0 else 9
			var leg := root.inverse()*(-body[thigh].basis.y)
			var front := layout.pivots[first].z>0.06
			var raise := clampf(atan2(-leg.z,maxf(0.01,-leg.y)),0.0,1.54)
			pitch = raise*(0.66 if layout.small else 0.76) if front else minf(0.0,pitch*0.52)
			if front:
				var rise := 0.096 if layout.small else 0.129
				lift = Vector3(0,rise,-0.027)*smoothstep(0.34,1.55,raise)
			else:
				pitch -= maxf(0.0,leg.z)*0.31
			spread = side*(0.05+air_speed*0.09+updraft*0.14)
			lateral *= 0.22
			twist *= 0.24
		var lift_rate := 43.0 if lift.y>lifts[first].y else 21.0
		lifts[first] = lifts[first].lerp(lift,1.0-exp(-lift_rate*dt))
		var base_wave := wind_phase+side*1.47+kind*0.92
		# Strictly zero flutter when stationary so zero idle sine leaks into Panel -> Sash/TailCoat!
		var flutter := motion_gate*(0.018+air_speed*0.046)
		var goal := Vector3(
			pitch+flutter*sin(base_wave),
			twist+flutter*0.85*sin(base_wave*1.18),
			lateral+spread+flutter*cos(base_wave*0.92)
		)*gain
		for j in count:
			var i := first+j
			var f := (j+1.0)/count
			var target := goal*(0.36+0.64*pow(f,1.28))
			var delay := (0.010 if kind==Layout.HEM else 0.038)*gain
			target += lag[base]*(delay*f)
			if j>0:
				target = target.lerp(angles[i-1]+goal*0.52/count,0.66)
			var w_link := wn*(1.12-0.30*f)
			var zeta := lerpf(zeta_root,zeta_tip,f)
			var wd := w_link*sqrt(maxf(0.01,1.0-zeta*zeta))
			var decay := exp(-zeta*w_link*slice)
			var cs := cos(wd*slice)
			var sn := sin(wd*slice)
			var x := angles[i]-target
			var v := rates[i]
			var b_coef := (v+x*(zeta*w_link))/wd
			angles[i] = target+(x*cs+b_coef*sn)*decay
			rates[i] = ((b_coef*wd-x*(zeta*w_link))*cs-(x*wd+b_coef*(zeta*w_link))*sn)*decay
		var parent := bones[base]
		for j in count:
			var i := first+j
			var pin := layout.pivots[i]
			var axis := (root*Basis.from_euler(angles[i])*Layout.TURN).scaled(Vector3.ONE*scale_factor)
			var anchor := parent*pin
			if j==0: anchor += root*lifts[first]
			var bend := Quaternion.IDENTITY
			var hem_gate := 0.58 if layout.grid<0 else 0.41
			if kind==Layout.HEM and count>1 and floor_up.dot(anchor)-floor_dist<hem_gate:
				var chord := layout.pivots[i+1]-pin if j<count-1 else pin-layout.pivots[i-1]
				var segment := axis*chord
				var reach := segment.length()
				var height := floor_up.dot(anchor)-floor_dist
				var end := height+segment.dot(floor_up)
				var clearance := 0.052
				if end<clearance+0.024 and reach>0.001:
					var tangent := segment.slide(floor_up)
					var span := tangent.length()
					var bias_dir := Vector3(0.38*side,0,1).slide(floor_up)
					tangent = (tangent+bias_dir*maxf(0.0,0.034-span)).normalized()
					var rise := clampf((clearance-height)/reach,-0.998,0.86)
					var goal_dir := tangent*sqrt(1.0-rise*rise)+floor_up*rise
					var q := Quaternion(segment.normalized(),goal_dir.normalized())
					var w_max := 0.985 if layout.grid<0 else 0.56
					var weight := (1.0-smoothstep(clearance-0.021,clearance+0.024,end))*w_max
					bend = Quaternion.IDENTITY.slerp(q,weight)
			if bend.w<0.99999 or bends[i].w<0.99999:
				var rate := 185.0 if bend.w<bends[i].w else 47.0
				bends[i] = bends[i].slerp(bend,1.0-exp(-rate*dt)).normalized()
				axis = Basis(bends[i])*axis
			var result := Transform3D(axis,anchor-axis*pin)
			bones[i] = result
			parent = result
