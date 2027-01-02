extends RefCounted

# Coordinator for character secondary cloth & hair motion:
# - Analytical under-damped oscillators for lightweight guide chains (FRINGE bangs & HEM skirt guides)
# - Periodic 16x4 PBD PanelSolver for pleated skirts (with live tangent-frame normal reconstruction)
# - Momentum-conserving 240 Hz XPBD particle solver for all long hair, sashes, capes, and open cloth sheets
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Panels = preload("res://scripts/characters/panel_solver.gd")
const XPBD = preload("res://scripts/characters/xpbd_cloth.gd")
const Chains = preload("res://scripts/characters/cloth/secondary_chain_solver.gd")

var panels: Panels
var xpbd: XPBD
var layout: Layout
var angles := PackedVector3Array()
var rates := PackedVector3Array()
var lifts := PackedVector3Array()
var bends: Array[Quaternion] = []
var anchors := [Basis.IDENTITY,Basis.IDENTITY,Basis.IDENTITY]
var lag := PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var last_speed := Vector3.ZERO
var acceleration := Vector3.ZERO
var turn := 0.0
var last_yaw := 0.0
var age := 0.0
var wind_phase := 0.0
var world_wind := Vector3.ZERO
var _panel_bloom := 0.0
var seeded := false
const STEP := 1.0/XPBD.SUBSTEP_HZ
var _remainder := 0.0
var _sampled := false
var _sample_velocity := Vector3.ZERO
var _sample_yaw := 0.0
var _still_time := 0.0
var _groups := 0
var _sleep_pos := PackedVector3Array()
var _driver := PackedInt32Array()
var _carry: Array[Transform3D] = []
var prev_body: Array[Transform3D] = []
var _joints: Array[Transform3D] = []
var _pose: Array[Transform3D] = []
var _panel_tail := 0.0
var _old_points := PackedVector3Array()
var _points := PackedVector3Array()
var _old_pins: Array[Transform3D] = []
var _pins := PackedInt32Array()
var _xp_joints: Array[Transform3D] = []
var _xp_pose: Array[Transform3D] = []
var _quiet_pose: Array[Transform3D] = []
var _quiet_time := 0.0
var _settled_time := 0.0
var prev_normal := Vector3.UP
var prev_dist := 0.0

# Residual air relative to the forced drift. The locomotion velocity fed to
# the cloth already excludes this drift on both local and remote runners.
static func vortex_flow(to_eye: Vector3, elapsed: float, duration: float) -> Vector3:
	to_eye.y = 0.0
	var distance := to_eye.length()
	var radial := to_eye / maxf(distance, 3.0)
	var core := 1.0 - smoothstep(4.0, 24.0, distance)
	var flow := radial * (6.0 + 2.0 * core)
	flow += (Vector3.UP.cross(radial) * 5.0 + Vector3.UP * 3.8) * core
	return flow * smoothstep(0.0, 0.8, elapsed) * smoothstep(0.0, 1.4, duration-elapsed)

func setup(plan: Layout) -> void:
	layout = plan
	panels = null
	if plan.grid>=0:
		panels = Panels.new()
		panels.setup(plan)
	xpbd = XPBD.new()
	xpbd.setup(plan)
	prev_body.resize(15)
	_sleep_pos.resize(xpbd.pos.size())
	_groups = 0
	for tag in xpbd.group_tag: _groups |= 1 << tag
	_carry.resize(3)
	_driver.resize(plan.names.size())
	_driver.fill(0)
	for link in plan.chains + plan.xpbd_strands:
		for j in link.count: _driver[link.first+j] = link.base
	for sheet in plan.xpbd_sheets:
		for j in sheet.rows*sheet.cols: _driver[sheet.first+j] = sheet.base
	_joints.resize(15)
	_pose.resize(plan.names.size())
	_xp_joints.resize(15)
	_quiet_pose.resize(15)
	_xp_pose.resize(plan.names.size())
	_old_pins.resize(plan.names.size())
	_pins.clear()
	for pin in xpbd.anchor_bone:
		if pin>=15 and not _pins.has(pin): _pins.append(pin)
	_points.resize(Panels.SIZE if panels else 0)
	_old_points.resize(_points.size())
	angles.resize(plan.names.size())
	rates.resize(plan.names.size())
	lifts.resize(plan.names.size())
	bends.resize(plan.names.size())
	reset()

func reset() -> void:
	_remainder = 0.0
	_panel_tail = 0.0
	_quiet_time = 0.0
	_settled_time = 0.0
	_sampled = false
	_still_time = 0.0
	last_speed = Vector3.ZERO
	last_yaw = 0.0
	seeded = false
	age = 0.0
	wind_phase = 0.0
	world_wind = Vector3.ZERO
	_panel_bloom = 0.0
	if panels: panels.reset()
	if xpbd: xpbd.reset()
	angles.fill(Vector3.ZERO)
	rates.fill(Vector3.ZERO)
	lifts.fill(Vector3.ZERO)
	bends.fill(Quaternion.IDENTITY)
	lag.fill(Vector3.ZERO)
	turn = 0.0
	acceleration = Vector3.ZERO

func add_gust(local_vel_impulse: Vector3, radial_bloom: float = 0.0, duration: float = 0.30) -> void:
	if xpbd == null: return
	xpbd.sleep_mask = 0
	_still_time = 0.0
	_settled_time = 0.0
	_quiet_time = 0.0
	xpbd.apply_gust(local_vel_impulse, radial_bloom, duration)
	_panel_bloom = maxf(_panel_bloom, radial_bloom)

func _stationary(body: Array[Transform3D], velocity: Vector3, yaw: float, normal: Vector3, dist: float) -> bool:
	if world_wind.length_squared() > 1e-4 or (xpbd and xpbd.has_active_gust()) or _panel_bloom > 0.005:
		return false
	if not _sampled or _sample_velocity != Vector3.ZERO or velocity != Vector3.ZERO or yaw != _sample_yaw or normal != prev_normal or dist != prev_dist:
		return false
	for i in 15:
		if prev_body[i] != body[i]: return false
	return true

# Compare with a fixed reference, so small per-frame motion cannot accumulate unnoticed.
func _quiet(dt: float,body: Array[Transform3D],velocity: Vector3,yaw: float,normal: Vector3,dist: float) -> bool:
	if world_wind.length_squared() > 1e-4 or (xpbd and xpbd.has_active_gust()) or _panel_bloom > 0.005:
		_quiet_time = 0.0
		return false
	if not xpbd.warm or velocity.length_squared()>1e-6 or yaw!=_sample_yaw or normal!=prev_normal or dist!=prev_dist:
		_quiet_time = 0.0
		return false
	if _quiet_time==0.0:
		for i in 15: _quiet_pose[i] = body[i]
	for i in 15:
		var ref := _quiet_pose[i]
		if ref.origin.distance_squared_to(body[i].origin)>1e-8 or ref.basis.x.distance_squared_to(body[i].basis.x)>1e-7 or ref.basis.y.distance_squared_to(body[i].basis.y)>1e-7:
			_quiet_time = 0.0
			return false
	_quiet_time += dt
	return _quiet_time>=0.18

func _resting(dt: float) -> bool:
	# Direct pos/vel writes wake the affected group without disturbing its neighbours.
	var mask := xpbd.sleep_mask
	if mask != 0:
		for i in xpbd.vel.size():
			var bit := 1 << xpbd.group_tag[i]
			if (mask & bit) != 0 and (xpbd.vel[i] != Vector3.ZERO or xpbd.pos[i] != _sleep_pos[i]):
				mask &= ~bit
		if mask != xpbd.sleep_mask:
			xpbd.sleep_mask = mask
			_still_time = 0.0
			_settled_time = 0.0
			return false
		if mask == _groups: return true
	_still_time += dt
	if _still_time < 1.10: return false
	for v in xpbd.vel:
		if v.length_squared()>0.0004:
			_settled_time = 0.0
			return false
	_settled_time += dt
	if _still_time<1.25 or _settled_time<0.05: return false
	for i in xpbd.pos.size(): _sleep_pos[i] = xpbd.pos[i]
	xpbd.vel.fill(Vector3.ZERO)
	xpbd.sleep_mask = _groups
	return true

# Sample all collision drivers on the same timeline as the constraints.
func _sample_drivers(body: Array[Transform3D], bones: Array[Transform3D], t: float,
		joints: Array[Transform3D], pose: Array[Transform3D]) -> void:
	for i in 15:
		if t >= 1.0 or prev_body[i]==body[i]:
			joints[i] = body[i]
			pose[i] = bones[i]
			continue
		var joint := prev_body[i].interpolate_with(body[i],t)
		if is_same(body,bones):
			pose[i] = joint
		elif i<3:
			var scale := layout.scale*(layout.head_scale if i==2 else 1.0)
			var b := (joint.basis*layout.rest_axis[i]).scaled(Vector3.ONE*scale)
			pose[i] = Transform3D(b,joint.origin-b*layout.pivots[i])
		else:
			var base := 0 if (i==3 or i==9) else (1 if (i==6 or i==12) else i-1)
			var start := prev_body[base].inverse()*prev_body[i].origin
			var end := body[base].inverse()*body[i].origin
			joint.origin = joints[base]*start.lerp(end,t)
			# The sleeve pin needs the skin transform at each substep too.
			if i == 7 or i == 13:
				var axis := (joint.basis * layout.rest_axis[i]).scaled(Vector3.ONE * layout.scale)
				pose[i] = Transform3D(axis, joint.origin - axis * layout.pivots[i])
		joints[i] = joint

func _remember(body: Array[Transform3D],velocity: Vector3,yaw: float,normal: Vector3,dist: float) -> void:
	_sample_velocity = velocity
	_sample_yaw = yaw
	_sampled = true
	for i in 15: prev_body[i] = body[i]
	prev_normal = normal
	prev_dist = dist

func _seed_pose(body: Array[Transform3D],bones: Array[Transform3D],velocity: Vector3,yaw: float,normal: Vector3,dist: float) -> void:
	_remember(body,velocity,yaw,normal,dist)
	# Seed rest transforms on their live parent even when no tick is due.
	for i in bones.size():
		var source := i if i<15 or i>=layout.names.size()-8 else _driver[i]
		_pose[i] = bones[source]
		_xp_pose[i] = bones[source]
	for i in 15:
		_joints[i] = body[i]
		_xp_joints[i] = body[i]
	last_speed = velocity
	last_yaw = yaw
	for k in 3: anchors[k] = body[k].basis
	seeded = true

# Between ticks transport whole attached groups to the current driver.
# Never feed a fractional display pose back into the solver or the finger joints.
func _present(body: Array[Transform3D], bones: Array[Transform3D]) -> void:
	var end := layout.names.size()-8
	for i in range(15,end): bones[i] = _pose[i]
	if _panel_tail>0.0:
		for i in 3: _carry[i] = body[i]*_joints[i].inverse()
		for i in range(15,end): bones[i] = _carry[_driver[i]]*_pose[i]
	if not xpbd.warm: return
	if _remainder>0.0:
		for i in 3: _carry[i] = body[i]*_xp_joints[i].inverse()
		for i in xpbd.bone_idx: bones[i] = _carry[_driver[i]]*_xp_pose[i]
	else:
		for i in xpbd.bone_idx: bones[i] = _xp_pose[i]

func update(dt: float,velocity: Vector3,yaw: float,body: Array[Transform3D],bones: Array[Transform3D],floor_up:=Vector3.UP,floor_dist:=-1.0) -> void:
	dt = clampf(dt,0.0,0.1)
	if not seeded: _seed_pose(body,bones,velocity,yaw,floor_up,floor_dist)
	if dt<=0.0:
		_present(body,bones)
		return
	if _stationary(body,velocity,yaw,floor_up,floor_dist) or _quiet(dt,body,velocity,yaw,floor_up,floor_dist):
		if _resting(dt):
			age += dt
			_present(body,bones)
			return
	else:
		_still_time = 0.0
		_settled_time = 0.0
		xpbd.sleep_mask = 0

	# Panels retain their original frame slices (one at 120 Hz). At >240 Hz
	# defer only the unfinished tail. XPBD timestamps always refer to this frame.
	var total := _remainder+dt
	var ticks := floori((total+1e-10)/STEP)
	var tail := maxf(0.0,total-ticks*STEP)
	if ticks==0:
		_panel_tail += dt
		_remainder = tail
		_remember(body,velocity,yaw,floor_up,floor_dist)
		_present(body,bones)
		return
	var end_time := dt if dt>=STEP else ticks*STEP-_remainder
	var span := end_time+_panel_tail
	# A switch from a fractional frame to high refresh may put the next
	# XPBD tick only microseconds away. Carry that panel interval forward.
	var advance_panel := span>=STEP*0.5
	var slices := maxi(1,ceili(span*119.99))
	var tick := 0
	for k in slices:
		var slice := span/slices
		var finish := (k+1)*slice-_panel_tail
		var t := clampf(finish/dt,0.0,1.0)
		if t>0.999999: t = 1.0
		var interpolate := advance_panel and xpbd.warm and (tick+1)*STEP-_remainder<finish-1e-10
		if interpolate:
			for pin in _pins: _old_pins[pin] = _pose[pin]
			if panels:
				for i in _points.size(): _old_points[i] = panels.point[i]
		if advance_panel:
			_sample_drivers(body,bones,t,_joints,_pose)
			_step(slice,_sample_velocity.lerp(velocity,t),lerp_angle(_sample_yaw,yaw,t),
				_joints,_pose,prev_normal.slerp(floor_up,t),lerpf(prev_dist,floor_dist,t))
		while tick<ticks and (tick+1)*STEP-_remainder<=finish+1e-10:
			tick += 1
			var instant := tick*STEP-_remainder
			var u := clampf(instant/dt,0.0,1.0)
			var blend := clampf(1.0-(finish-instant)/slice,0.0,1.0) if interpolate else 1.0
			_sample_drivers(body,bones,u,_xp_joints,_xp_pose)
			for pin in _pins:
				_xp_pose[pin] = _old_pins[pin].interpolate_with(_pose[pin],blend) if blend<1.0 else _pose[pin]
			if panels:
				for i in _points.size():
					_points[i] = _old_points[i].lerp(panels.point[i],blend) if blend<1.0 else panels.point[i]
			xpbd.solve_substep(_sample_velocity.lerp(velocity,u),lerp_angle(_sample_yaw,yaw,u),
				_xp_joints,_xp_pose,prev_normal.slerp(floor_up,u),lerpf(prev_dist,floor_dist,u),angles,_points,world_wind)
	_remainder = tail
	_panel_tail = maxf(0.0,dt-end_time) if advance_panel else _panel_tail+dt
	_remember(body,velocity,yaw,floor_up,floor_dist)
	_present(body,bones)

func _step(dt: float,velocity: Vector3,yaw: float,body: Array[Transform3D],bones: Array[Transform3D],floor_up: Vector3,floor_dist: float) -> void:
	var local := Basis(Vector3.UP,-yaw)
	var wind := local*(velocity - world_wind)
	var drag := 1.0-exp(-16.0*dt)
	acceleration = acceleration.lerp((velocity-last_speed)/dt,drag).limit_length(130.0)
	turn = clampf(lerpf(turn,angle_difference(last_yaw,yaw)/dt,drag),-8.0,8.0)
	last_speed = velocity
	last_yaw = yaw
	age += dt
	_panel_bloom *= exp(-5.8 * dt)
	if _panel_bloom < 0.002: _panel_bloom = 0.0
	var air_spd := wind.length()
	var air_speed := smoothstep(0.0,16.0,air_spd)
	var motion_gate := smoothstep(0.35,3.0,air_spd)
	wind_phase += dt*(2.45+air_speed*4.95)*motion_gate
	for k in 3:
		var delta: Quaternion = (body[k].basis.inverse()*anchors[k]).get_rotation_quaternion()
		if delta.w<0.0: delta = -delta
		var spin := (Vector3(delta.x,delta.y,delta.z)*(2.0/dt)).limit_length(10.0)
		lag[k] = lag[k].lerp(spin,1.0-exp(-21.0*dt))
		anchors[k] = body[k].basis
	var impulse := local*acceleration
	var land_bloom := clampf((impulse.y - 8.0) * 0.032, 0.0, 0.48)
	var bloom_now := clampf(_panel_bloom + land_bloom, 0.0, 0.92)
	Chains.solve(self,dt,body,bones,floor_up,floor_dist,wind,impulse,air_speed,motion_gate)
	if panels and xpbd.sleep_mask == 0:
		panels.solve(dt,body,bones,floor_up,floor_dist,wind,turn,wind_phase,bloom_now)
