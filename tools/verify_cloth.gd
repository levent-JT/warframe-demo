extends SceneTree

# Headless, no baked mesh or rendering device needed. Drive the real chain
# and 16x4 solver through a turn, a low slide, an aerial roll and a landing.
# --layers also checks the two skinned garments at three fixed frames.
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Fabric = preload("res://scripts/characters/fabric_motion.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const N := Layout.COLUMNS
const SIZE := N*Layout.ROWS
const DURATION := 3.2
const BASE := 120
var plan: Layout
var body: Array[Transform3D] = []
var skin: Array[Transform3D] = []
var cloth := Fabric.new()
var belt := Skeleton3D.new()
var reference: Array[PackedVector3Array] = []
var inspect_mesh := false
var inspect_layers := false
var mesh_data := []
var shells := PackedByteArray()
var failures := 0
var floor_up := Vector3.UP
var height := 0.0
var velocity := Vector3.ZERO
var yaw := 0.0

func _initialize() -> void:
	body.resize(15)
	body.fill(Transform3D.IDENTITY)
	for i in N: belt.add_bone("Belt%d"%i)
	var heroes := Roster.CUSTOM.keys()
	for opt in OS.get_cmdline_user_args():
		if opt=="--layers": inspect_layers = true
		if opt=="--mesh" or inspect_layers: inspect_mesh = true
		if opt.begins_with("--hero="): heroes = [opt.get_slice("=",1)]
	for hero in heroes:
		plan = Layout.new(hero)
		skin.resize(plan.names.size())
		skin.fill(Transform3D.IDENTITY)
		cloth = Fabric.new()
		cloth.setup(plan)
		print("Cloth ",hero)
		if inspect_mesh:
			var path: String = "res://assets/models/"+hero+"_play.res"
			if not ResourceLoader.exists(path):
				push_error("Missing playable mesh "+path)
				failures += 1
				continue
			var garment := load(path) as ArrayMesh
			var surf_names := ["Atelier0","Outfit0"]
			if hero=="keqing": surf_names = ["Keqing17","Keqing15","Keqing13","Keqing9"]
			elif hero=="nahida": surf_names = ["Body1","Body2","Body3","Body0"]
			var m_v := PackedVector3Array(); var m_b := PackedInt32Array(); var m_w := PackedFloat32Array(); var m_i := PackedInt32Array()
			for sn in surf_names:
				var si := garment.surface_find_by_name(sn)
				if si<0: continue
				var sa := garment.surface_get_arrays(si)
				var off := m_v.size()
				m_v.append_array(sa[Mesh.ARRAY_VERTEX])
				m_b.append_array(sa[Mesh.ARRAY_BONES])
				m_w.append_array(sa[Mesh.ARRAY_WEIGHTS])
				var sidx: PackedInt32Array = sa[Mesh.ARRAY_INDEX]
				for k in sidx.size(): m_i.append(sidx[k]+off)
			if not m_v.is_empty():
				mesh_data = []
				mesh_data.resize(Mesh.ARRAY_MAX)
				mesh_data[Mesh.ARRAY_VERTEX] = m_v
				mesh_data[Mesh.ARRAY_BONES] = m_b
				mesh_data[Mesh.ARRAY_WEIGHTS] = m_w
				mesh_data[Mesh.ARRAY_INDEX] = m_i
				if inspect_layers and plan.grid>=0: shells = _shell_labels()
		reference.clear()
		for hz in [BASE,15,30,60,240,0]:
			_replay(hz)
		_verify_idle_stillness(hero)
		if plan.xpbd_sheets.size()>=2:
			_verify_sheet_decoupling(hero)
	print("Cloth failures ",failures)
	belt.free()
	quit(1 if failures else 0)

func _joint(i: int,p: Vector3,axis: Basis) -> void:
	body[i] = Transform3D(axis,p)
	var scale := plan.scale*(plan.head_scale if i==2 else 1.0)
	var align := (axis*plan.rest_axis[i]).scaled(Vector3.ONE*scale)
	skin[i] = Transform3D(align,p-align*plan.pivots[i])

func _pose(t: float) -> void:
	var slide := smoothstep(0.38,0.63,t)*(1.0-smoothstep(0.82,1.02,t))
	var roll := smoothstep(1.04,1.45,t)+smoothstep(2.23,2.64,t)
	var tuck := smoothstep(2.22,2.35,t)*(1.0-smoothstep(2.55,2.72,t))
	var jump := sin(PI*clampf((t-0.96)/0.68,0,1))
	var landing := smoothstep(1.61,1.68,t)*(1.0-smoothstep(1.68,1.93,t))
	var stride := sin(TAU*2.4*t)*(1.0-slide)*(1.0-jump)*(1.0-smoothstep(1.84,2.22,t))
	var slope := Basis(Vector3.FORWARD,slide*0.17)
	floor_up = slope.y
	height = -jump*1.9
	yaw = wrapf(3.24*smoothstep(0.32,0.58,t)-3.9*smoothstep(1.72,1.94,t),-PI,PI)
	velocity = Basis(Vector3.UP,yaw)*Vector3(0,8.7*cos(PI*(t-0.96)/0.68) if t>0.96 and t<1.64 else 0.0,-12.0*(1.0-smoothstep(1.93,2.08,t)))
	var pelvis := slope*Basis.from_euler(Vector3(-TAU*roll,0.32*slide,-0.17*slide))
	var centre := floor_up*(0.93-0.78*slide-0.32*landing-0.29*tuck)
	_joint(0,centre,pelvis)
	_joint(1,skin[0]*plan.pivots[1],pelvis*Basis(Vector3.RIGHT,0.48*slide-0.19-0.85*tuck))
	_joint(2,skin[1]*plan.pivots[2],pelvis*Basis(Vector3.RIGHT,-1.62*tuck)*Basis(Vector3.UP,0.31*sin(t*9)))
	# The driver's crown clearance applies before the fabric update. A
	# sewn hair root follows the rigid head and cannot bend out of a floor.
	var crown := body[2]*Vector3(0,0.143*plan.head_scale,0)
	var support := maxf(0.0,height+0.178*plan.head_scale-floor_up.dot(crown))
	for c in plan.chains:
		if c.kind!=Layout.HAIR: continue
		var pin := skin[2]*plan.pivots[c.first]
		support = maxf(support,height+0.014-floor_up.dot(pin))
	for i in 3:
		body[i].origin += floor_up*support
		skin[i].origin += floor_up*support
	for side in 2:
		var i := 3+6*side
		var s := side*2.0-1.0
		var lift := 0.28+0.84*stride*s+0.97*landing+1.14*jump
		lift = lerpf(lift,1.86+0.37*s,slide)
		lift = lerpf(lift,2.39+s*0.13,tuck)
		var leg := pelvis*Basis.from_euler(Vector3(lift,0.0,s*(0.08+slide*0.31)))
		_joint(i,skin[0]*plan.pivots[i],leg)
		var shin := pelvis*Basis(Vector3.RIGHT,lerpf(-0.63+stride*s*0.36-0.46*tuck,1.13-0.39*s,slide))
		_joint(i+1,body[i].origin-leg.y*plan.lengths.x,shin)
		_joint(i+2,body[i+1].origin-shin.y*plan.lengths.y,shin)
		# Drive realistic arm poses (rifle carry + slide/roll tuck) so XPBD arm capsules are live!
		var arm_i := i+3
		var sh_p := skin[1]*plan.pivots[arm_i]
		var u_len := plan.pivots[arm_i].distance_to(plan.pivots[arm_i+1])*plan.scale
		var f_len := plan.pivots[arm_i+1].distance_to(plan.pivots[arm_i+2])*plan.scale
		var u_rot := body[1].basis*Basis.from_euler(Vector3(0.45+0.35*tuck-0.25*slide,0.0,s*(0.38+0.20*stride)))
		var f_rot := u_rot*Basis.from_euler(Vector3(0.85+0.45*tuck,0.0,s*-0.22))
		_joint(arm_i,sh_p,u_rot)
		_joint(arm_i+1,sh_p-u_rot.y*u_len,f_rot)
		_joint(arm_i+2,body[arm_i+1].origin-f_rot.y*f_len,f_rot)

func _clearance(p: Vector3,i: int,r: float) -> float:
	var a := body[i].origin
	var ab := body[i+1].origin-a
	var u := clampf((p-a).dot(ab)/ab.length_squared(),0,1)
	return (p-a-u*ab).length()-r*(1.0-0.26*u)

func _replay(hz: int) -> void:
	# The mixed run shares timestamps with the reference but includes
	# dropped frames on either side of direction changes and contact.
	const JITTER := [1,1,1,4,1,2,1,8,1,1,2,1]
	var clock := hz if hz>0 else BASE
	var worst_leg := 1.0
	var worst_floor := 1.0
	var peak_rate := 0.0
	var worst_stretch := 1.0
	var peak_time := 0.0
	var turn_peak := 0.0
	var chain_peak := 0.0
	var chain_name := ""
	var panel_rot_peak := 0.0
	var sheet_rot_peak := 0.0
	var sheet_warp_max := 1.0
	var sheet_weft_max := 1.0
	var previous_chain: Array[Quaternion] = []
	previous_chain.resize(plan.names.size())
	previous_chain.fill(Quaternion.IDENTITY)
	var below_edges := 0
	var min_mid := 1.0
	var min_edge := Vector3.ZERO
	var worst_change := 0.0
	var largest_step := 0.0
	var motion := 0.0
	var has_grid := plan.grid>=0
	var local_previous := PackedVector3Array()
	var edge_previous := PackedFloat32Array()
	if has_grid:
		local_previous.resize(SIZE)
		edge_previous.resize(cloth.panels.distances.size())
	var slide_peak := 0.0
	var slide_time := 0.0
	var slide_edge := Vector2i.ZERO
	var slide_guide := 0.0
	var slide_pose: Array[Transform3D] = []
	var peak_edge := Vector2i.ZERO
	var peak_guide := 0.0
	var peak_pose: Array[Transform3D] = []
	var max_seam := 0.0
	var chain_ground := 1.0
	var error := 0.0
	var samples := 0
	var duration := 0
	var count := roundi(DURATION*clock)
	var panels := cloth.panels
	cloth.reset()
	var k := 0
	var frames := 0
	while k<count:
		var advance := 1 if hz>0 else mini(count-k,JITTER[frames%JITTER.size()])
		k += advance
		frames += 1
		var dt := float(advance)/clock
		_pose(float(k)/clock)
		var start := Time.get_ticks_usec()
		cloth.update(dt,velocity,yaw,body,skin,floor_up,height)
		duration += Time.get_ticks_usec()-start
		if has_grid:
			if hz==BASE:
				reference.append(panels.point.duplicate())
			# Fixed comparisons survive a shift in the time or location of a peak.
			if inspect_mesh and hz==BASE and k in [84,210,283]:
				var edge := Vector2i(51,52) if k==84 else (Vector2i(48,49) if k==210 else Vector2i(30,31))
				var rest := plan.pivots[plan.grid+edge.x].distance_to(plan.pivots[plan.grid+edge.y])*plan.scale
				print("  Fixed sample %.2fx"%[panels.point[edge.x].distance_to(panels.point[edge.y])/rest])
				_mesh_edges(skin,float(k)/clock,edge,panels.goal[edge.x].distance_to(panels.goal[edge.y])/rest,inspect_layers)
			if inspect_mesh and hz==240 and k==213:
				var ids := Vector2i(60,61)
				var rest := plan.pivots[plan.grid+60].distance_to(plan.pivots[plan.grid+61])*plan.scale
				print("  Original slide sample %.2fx"%[panels.point[60].distance_to(panels.point[61])/rest])
				_mesh_edges(skin,float(k)/clock,ids,panels.goal[60].distance_to(panels.goal[61])/rest)
			for i in N:
				var attachment := skin[0]*plan.pivots[plan.grid+i]
				max_seam = maxf(max_seam,attachment.distance_to(panels.point[i]))
				belt.set_bone_pose(i,skin[plan.grid+i])
				var drawn := belt.get_bone_pose(i)*plan.pivots[plan.grid+i]
				max_seam = maxf(max_seam,attachment.distance_to(drawn))
			var to_hip := body[0].inverse()
			for i in range(N,SIZE):
				var p := panels.point[i]
				var relative := to_hip*p
				if frames>1:
					var shift := relative.distance_to(local_previous[i])
					largest_step = maxf(largest_step,shift)
					motion += shift
				local_previous[i] = relative
				if not p.is_finite() or not panels.rate[i].is_finite() or (skin[plan.grid+i]*plan.pivots[plan.grid+i]).distance_to(p)>0.0001:
					push_error("Detached or invalid control point at tick %d"%k)
					failures += 1
					return
				var pq := (body[0].basis.transposed()*skin[plan.grid+i].basis.orthonormalized()).get_rotation_quaternion()
				if frames>1:
					panel_rot_peak = maxf(panel_rot_peak,previous_chain[plan.grid+i].angle_to(pq))
				previous_chain[plan.grid+i] = pq
				worst_floor = minf(worst_floor,floor_up.dot(p)-height)
				for j in [3,9]:
					worst_leg = minf(worst_leg,_clearance(p,j,0.098))
					worst_leg = minf(worst_leg,_clearance(p,j+1,0.070))
				peak_rate = maxf(peak_rate,panels.rate[i].length())
				if hz!=BASE and k*BASE%clock==0:
					error += p.distance_squared_to(reference[k*BASE/clock-1][i])
					samples += 1
		for c in plan.chains+plan.xpbd_strands:
			var type: int = c.kind
			if type==Layout.FRINGE: continue
			var last: int = c.first+c.count-1
			for i in range(c.first,last+1):
				var at := plan.pivots[i]
				var local_axis := body[c.base].basis.transposed()*skin[i].basis.orthonormalized()
				var q := local_axis.get_rotation_quaternion()
				if frames>1:
					var delta := previous_chain[i].angle_to(q)
					if delta>chain_peak:
						chain_peak = delta
						chain_name = "%s@%.4f"%[plan.names[i],float(k)/clock]
				previous_chain[i] = q
				if not skin[i].is_finite():
					push_error('Non-finite chain transform at tick %d'%k)
					failures += 1
					return
				if i>c.first:
					max_seam = maxf(max_seam,(skin[i-1]*at).distance_to(skin[i]*at))
				if i==last:
					at += Vector3(-0.06*c.side,-0.221,-0.094) if (type==Layout.SASH and not plan.wide_drape) else at-plan.pivots[i-1]
				chain_ground = minf(chain_ground,floor_up.dot(skin[i]*at)-height)
		for sh in plan.xpbd_sheets:
			var cols: int = sh.cols
			var rows: int = sh.rows
			for r in rows:
				for c in cols:
					var bi: int = sh.first+r*cols+c
					if not skin[bi].is_finite():
						push_error("Non-finite XPBD sheet transform at tick %d"%k)
						failures += 1
						return
					var wp := skin[bi]*plan.pivots[bi]
					chain_ground = minf(chain_ground,floor_up.dot(wp)-height)
					var sq := (body[sh.base].basis.transposed()*skin[bi].basis.orthonormalized()).get_rotation_quaternion()
					if frames>1:
						sheet_rot_peak = maxf(sheet_rot_peak,previous_chain[bi].angle_to(sq))
					previous_chain[bi] = sq
					if r+1<rows:
						var bi_dn: int = bi+cols
						var rest_w := plan.pivots[bi].distance_to(plan.pivots[bi_dn])*plan.scale
						sheet_warp_max = maxf(sheet_warp_max,wp.distance_to(skin[bi_dn]*plan.pivots[bi_dn])/rest_w)
					if c+1<cols:
						var bi_rt: int = bi+1
						var rest_f := plan.pivots[bi].distance_to(plan.pivots[bi_rt])*plan.scale
						sheet_weft_max = maxf(sheet_weft_max,wp.distance_to(skin[bi_rt]*plan.pivots[bi_rt])/rest_f)
		# Include ring midpoints. Testing the pins alone misses panels that straddle a leg.
		for i in (panels.distances.size() if has_grid else 0):
			var a := panels.point[panels.neighbors[i*2]]
			var b := panels.point[panels.neighbors[i*2+1]]
			var stretch := a.distance_to(b)/panels.distances[i]
			if i%3==1:
				var mid := (a+b)*0.5
				var gap := minf(minf(_clearance(mid,3,0.098),_clearance(mid,9,0.098)),minf(_clearance(mid,4,0.070),_clearance(mid,10,0.070)))
				if gap< -0.001: below_edges += 1
				if gap<min_mid:
					min_mid = gap
					min_edge = Vector3(panels.neighbors[i*2],panels.neighbors[i*2+1],float(k)/clock)
			if k>=2.23*clock and k<=2.65*clock: turn_peak = maxf(turn_peak,stretch)
			if frames>1:
				worst_change = maxf(worst_change,absf(stretch-edge_previous[i]))
			edge_previous[i] = stretch
			if stretch>slide_peak and k>=0.38*clock and k<=1.02*clock:
				slide_peak = stretch
				slide_time = float(k)/clock
				slide_edge = Vector2i(panels.neighbors[i*2],panels.neighbors[i*2+1])
				slide_guide = panels.goal[slide_edge.x].distance_to(panels.goal[slide_edge.y] if slide_edge.y>=N else b)/panels.distances[i]
				if inspect_mesh: slide_pose = skin.duplicate()
			if stretch>worst_stretch:
				worst_stretch = stretch
				peak_time = float(k)/clock
				peak_edge = Vector2i(panels.neighbors[i*2],panels.neighbors[i*2+1])
				peak_guide = panels.goal[peak_edge.x].distance_to(panels.goal[peak_edge.y] if peak_edge.y>=N else b)/panels.distances[i]
				if inspect_mesh: peak_pose = skin.duplicate()
	if inspect_mesh and has_grid:
		_mesh_edges(slide_pose,slide_time,slide_edge,slide_guide)
		if peak_time!=slide_time: _mesh_edges(peak_pose,peak_time,peak_edge,peak_guide)
	var chain_deg := rad_to_deg(chain_peak)
	var panel_deg := rad_to_deg(panel_rot_peak)
	var sheet_deg := rad_to_deg(sheet_rot_peak)
	print("  %s ring crossings >1 mm %d, min %.2f mm, rot chain %.1f deg (%s) panel %.1f deg sheet %.1f deg warp %.2fx weft %.2fx" % [
		"%3d Hz"%hz if hz>0 else "mixed",below_edges,1000*min_mid,chain_deg,chain_name,panel_deg,sheet_deg,sheet_warp_max,sheet_weft_max])
	var rms := sqrt(error/maxi(1,samples))
	cloth.reset()
	_pose(1.0/BASE)
	cloth.update(1.0/BASE,velocity,yaw,body,skin,floor_up,height)
	var reset := 0.0
	if has_grid:
		for i in SIZE:
			reset = maxf(reset,panels.point[i].distance_to(reference[0][i]))
	print("%s chain %.2f mm seam %.3f mm floor %.2f mm limb %.2f mm stretch %.2fx slide %.2fx roll %.2fx step %.1f mm change %.3f path %.2f m peak %.2f m/s RMS %.2f mm reset %.3f mm cost %d us" % [
		'%3d Hz'%hz if hz>0 else ' mixed',chain_ground*1000,max_seam*1000,worst_floor*1000,worst_leg*1000,worst_stretch,slide_peak,turn_peak,largest_step*1000,worst_change,motion/(SIZE-N),peak_rate,rms*1000,reset*1000,duration/frames])
	var stretched := (has_grid and (worst_stretch>2.0 or slide_peak>1.7 or turn_peak>1.95)) or sheet_warp_max>1.12 or sheet_weft_max>1.25
	var detached := chain_ground< -0.001 or max_seam>0.0001 or (has_grid and (worst_floor<0.01 or worst_leg<0.0 or min_mid<0.0))
	var unstable := (has_grid and (peak_rate>4.0 or reset>0.00001 or rms>0.025))
	# Normalize minimum hem path length by exact 16-column average skirt drop so shorter pleated/lotus
	# mini-skirts (Keqing 0.33 m, Nahida 0.37 m) enforce the exact same lively angular swing as full skirts!
	var avg_drop := 0.0
	for ci in N:
		avg_drop += plan.panel_top-plan.panel_bottom_at(ci*TAU/N)
	var skirt_h := clampf((avg_drop/N)*plan.scale/0.435,0.72,1.0)
	var frozen := has_grid and (motion/(SIZE-N)<1.70*skirt_h)
	var pop := has_grid and ((hz==120 and worst_change>0.37) or (hz==240 and worst_change>0.31))
	# Rotation continuity gates: catch any 150-180 deg twist/anti-flip discontinuity!
	var flip := (hz==120 and (chain_deg>95.0 or panel_deg>95.0 or sheet_deg>95.0)) or (hz==240 and (chain_deg>75.0 or panel_deg>75.0 or sheet_deg>75.0))
	if stretched or detached or unstable or frozen or pop or flip:
		push_error("Cloth %d Hz stretch %s, contact %s, unstable %s, frozen %s, pop %s, flip %s"%[
			hz,stretched,detached,unstable,frozen,pop,flip])
		failures += 1

func _verify_idle_stillness(hero: String) -> void:
	cloth.reset()
	_pose(0.0)
	velocity = Vector3.ZERO
	yaw = 0.0
	floor_up = Vector3.UP
	height = 0.0
	for k in 180:
		cloth.update(1.0/120.0,Vector3.ZERO,0.0,body,skin,Vector3.UP,0.0)
	var ref_p := cloth.xpbd.pos.duplicate()
	var ref_g := cloth.panels.point.duplicate() if plan.grid>=0 else PackedVector3Array()
	var max_drift := 0.0
	for k in 240:
		cloth.update(1.0/120.0,Vector3.ZERO,0.0,body,skin,Vector3.UP,0.0)
		for i in ref_p.size():
			max_drift = maxf(max_drift,cloth.xpbd.pos[i].distance_to(ref_p[i]))
		for i in ref_g.size():
			max_drift = maxf(max_drift,cloth.panels.point[i].distance_to(ref_g[i]))
	print("  Idle stillness ",hero," max drift %.4f mm"%(max_drift*1000.0))
	if max_drift>0.0005:
		push_error("Residual idle cloth oscillation on %s: %.3f mm"%[hero,max_drift*1000.0])
		failures += 1

func _verify_sheet_decoupling(hero: String) -> void:
	# Exact causal A/B test: settle 180 frames, record baseline R over 30 frames, then repeat with
	# an outward lateral impulse strictly on TailCoatL (-X in actor frame, away from TailCoatR).
	var sh_l: Dictionary = cloth.xpbd.sheets[0]
	var sh_r: Dictionary = cloth.xpbd.sheets[1]
	var fp_l: int = sh_l.first_p; var n_l: int = sh_l.cols*sh_l.rows
	var fp_r: int = sh_r.first_p; var n_r: int = sh_r.cols*sh_r.rows
	var base_r_frames: Array[PackedVector3Array] = []
	for trial in 2:
		cloth.reset()
		_pose(0.0)
		velocity = Vector3.ZERO; yaw = 0.0; floor_up = Vector3.UP; height = 0.0
		for k in 180:
			cloth.update(1.0/120.0,Vector3.ZERO,0.0,body,skin,Vector3.UP,0.0)
		if trial==1:
			for j in range(sh_l.cols,n_l):
				cloth.xpbd.vel[fp_l+j] += Vector3(-2.8,0.0,0.0)
		var max_l := 0.0; var max_r := 0.0
		for k in 30:
			cloth.update(1.0/120.0,Vector3.ZERO,0.0,body,skin,Vector3.UP,0.0)
			if trial==0:
				var snap := PackedVector3Array()
				for j in n_r: snap.append(cloth.xpbd.pos[fp_r+j])
				base_r_frames.append(snap)
			else:
				for j in range(sh_l.cols,n_l):
					max_l = maxf(max_l,cloth.xpbd.pos[fp_l+j].distance_to(cloth.xpbd._goals[fp_l+j]))
				var snap: PackedVector3Array = base_r_frames[k]
				for j in n_r:
					max_r = maxf(max_r,cloth.xpbd.pos[fp_r+j].distance_to(snap[j]))
		if trial==1:
			print("  Sheet decoupling ",hero," L_move=%.1f mm R_leak=%.4f mm"%[max_l*1000.0,max_r*1000.0])
			if max_l<0.015 or max_r>0.0005:
				push_error("Swallowtails coupled on %s (L=%.1f mm, R=%.4f mm)"%[hero,max_l*1000.0,max_r*1000.0])
				failures += 1

# Run with --mesh to check the actual skinned triangle edges, before
# shader projection, at the peak control-grid strain of each replay.
func _mesh_edges(pose: Array[Transform3D],time: float,edge: Vector2i,driver: float,compare_layers:=false) -> void:
	var vertices: PackedVector3Array = mesh_data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = mesh_data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = mesh_data[Mesh.ARRAY_WEIGHTS]
	var triangles: PackedInt32Array = mesh_data[Mesh.ARRAY_INDEX]
	var current := PackedVector3Array()
	var is_panel := PackedByteArray()
	var is_cloth := PackedByteArray()
	current.resize(vertices.size())
	is_panel.resize(vertices.size())
	is_cloth.resize(vertices.size())
	var finger_start := plan.names.size()-8
	for i in vertices.size():
		var panel := false
		var any_cloth := false
		var p := Vector3.ZERO
		for j in 4:
			var k := i*4+j
			if weights[k]<=0.0: continue
			if ids[k]>=plan.grid and ids[k]<plan.grid+SIZE: panel = true
			if ids[k]>=15 and ids[k]<finger_start: any_cloth = true
			p += (pose[ids[k]]*vertices[i])*weights[k]
		if any_cloth:
			current[i] = p
			is_cloth[i] = 1
			is_panel[i] = 1 if panel else 0
	if compare_layers: _layer_crossings(current,time)
	var ratios := PackedFloat32Array()
	var all_ratios := PackedFloat32Array()
	for i in triangles.size():
		var a := triangles[i]
		var b := triangles[i+1 if i%3<2 else i-2]
		if is_cloth[a]==0 or is_cloth[b]==0: continue
		var rest := vertices[a].distance_to(vertices[b])*plan.scale
		if rest>0.0001:
			var r := current[a].distance_to(current[b])/rest
			all_ratios.append(r)
			if is_panel[a]!=0 and is_panel[b]!=0: ratios.append(r)
	if ratios.is_empty():
		push_error("No panel triangles in garment")
		failures += 1
		return
	ratios.sort()
	all_ratios.sort()
	print("  t %.4fs controls %d-%d driver %.2fx panel p99 %.2fx max %.2fx | all-cloth p99 %.2fx max %.2fx (%d/%d)"%[
		time,edge.x,edge.y,driver,ratios[int(ratios.size()*0.99)],ratios[-1],all_ratios[int(all_ratios.size()*0.99)],all_ratios[-1],ratios.size(),all_ratios.size()])

# Count actual intersections between the overskirt edges and underskirt
# triangles after CPU skinning. A control normal flipping is only a warning,
# while these intersections test both baked surfaces at the same time.
func _layer_crossings(positions: PackedVector3Array,time: float) -> void:
	var triangles: PackedInt32Array = mesh_data[Mesh.ARRAY_INDEX]
	var inner := {}
	var outer := {}
	const SCALE := 32.0
	for i in range(0,triangles.size(),3):
		var label := shells[triangles[i]]
		if label==1:
			var a := positions[triangles[i]]*SCALE
			var b := positions[triangles[i+1]]*SCALE
			var c := positions[triangles[i+2]]*SCALE
			var lo := Vector3i(a.min(b).min(c).floor())
			var hi := Vector3i(a.max(b).max(c).floor())
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					for z in range(lo.z,hi.z+1):
						var key := Vector3i(x,y,z)
						if not inner.has(key): inner[key] = []
						inner[key].append(i)
		elif label==2:
			for j in 3:
				var a := triangles[i+j]
				var b := triangles[i+(j+1)%3]
				outer[Vector2i(mini(a,b),maxi(a,b))] = true
	if inner.is_empty() or outer.is_empty():
		push_error("No paired skirt layers found for --layers")
		failures += 1
		return
	var hits := 0
	for pair: Vector2i in outer:
		var a := positions[pair.x]*SCALE
		var b := positions[pair.y]*SCALE
		var lo := Vector3i(a.min(b).floor())
		var hi := Vector3i(a.max(b).floor())
		var hit := false
		for x in range(lo.x,hi.x+1):
			if hit: break
			for y in range(lo.y,hi.y+1):
				if hit: break
				for z in range(lo.z,hi.z+1):
					if hit: break
					var key := Vector3i(x,y,z)
					if not inner.has(key): continue
					for i: int in inner[key]:
						var r := positions[triangles[i]]*SCALE
						var s := positions[triangles[i+1]]*SCALE
						var t := positions[triangles[i+2]]*SCALE
						if Geometry3D.segment_intersects_triangle(a,b,r,s,t)!=null:
							hits += 1
							hit = true
							break
	print("  Layers t=%.4f %d / %d crossing edges"%[time,hits,outer.size()])

# Material IDs do not identify the two shells on every cut. Group the
# panel triangles by connectivity, then use their belt widths to tell the
# outer layer from its lining. Exclude unattached embroidery and buttons.
func _shell_labels() -> PackedByteArray:
	var vertices: PackedVector3Array = mesh_data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = mesh_data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = mesh_data[Mesh.ARRAY_WEIGHTS]
	var tris: PackedInt32Array = mesh_data[Mesh.ARRAY_INDEX]
	var parents := PackedInt32Array()
	parents.resize(vertices.size())
	parents.fill(-1)
	for i in vertices.size():
		for j in 4:
			var k := 4*i+j
			if weights[k]>0.0 and ids[k]>=plan.grid and ids[k]<plan.grid+SIZE:
				parents[i] = i
				break
	for i in range(0,tris.size(),3):
		var a := tris[i]
		if parents[a]<0: continue
		for j in [1,2]:
			var b := tris[i+j]
			if parents[b]<0: continue
			while parents[a]!=a: a = parents[a]
			while parents[b]!=b: b = parents[b]
			parents[maxi(a,b)] = mini(a,b)
	var parts := {}
	for i in vertices.size():
		if parents[i]<0: continue
		var root := parents[i]
		while parents[root]!=root: root = parents[root]
		parents[i] = root
		if absf(vertices[i].y-plan.panel_top)<0.0002:
			var radius := Vector2(vertices[i].x,vertices[i].z-0.03).length()
			parts[root] = parts.get(root,Vector2.ZERO)+Vector2(radius,1.0)
	var belts := parts.keys()
	belts.sort_custom(func(a,b): return parts[a].y>parts[b].y)
	var labels := PackedByteArray()
	labels.resize(vertices.size())
	if belts.size()<2: return labels
	var first: Vector2 = parts[belts[0]]
	var second: Vector2 = parts[belts[1]]
	var outside := 0 if first.x/first.y>second.x/second.y else 1
	for i in vertices.size():
		if parents[i]==belts[outside]: labels[i] = 2
		elif parents[i]==belts[1-outside]: labels[i] = 1
	return labels
