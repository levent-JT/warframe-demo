extends RefCounted

# Render-time collision and return damping. A single query shape is reused
# for headroom, shoulder travel and the predictive strafe sweep.
var _probe := PhysicsShapeQueryParameters3D.new()
var _head_drop := Vector2.ZERO
var eye_origin := Vector3.ZERO
var _reach := 1.0
var _reach_velocity := 0.0
var _release_delay := 0.0

func _init() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.17
	_probe.shape = sphere
	_probe.collision_mask = 1

func reset_reach() -> void:
	_reach = 1.0
	_reach_velocity = 0.0
	_release_delay = 0.0

func reset_headroom() -> void:
	_head_drop = Vector2.ZERO

# Exact critically damped response to a constant target. Retain velocity
# across cancellation, e.g. slide -> launch -> air roll -> landing.
static func spring(value: float, speed: float, goal: float, rate: float, dt: float) -> Vector2:
	var x := value-goal
	var term := (speed+rate*x)*dt
	var decay := exp(-rate*dt)
	return Vector2(goal+(x+term)*decay,(speed-rate*term)*decay)

func safe_eye(camera: Camera3D, render_body_position: Vector3, check_headroom: bool,
		crouch_height: float, dt: float, extra: float) -> float:
	eye_origin = camera.global_position
	var top := INF
	if check_headroom:
		var low := render_body_position+Vector3.UP*0.66
		_probe.transform = Transform3D(Basis.IDENTITY,low)
		_probe.motion = eye_origin-low+Vector3.UP*maxf(0.0,extra)
		var clearance := camera.get_world_3d().direct_space_state.cast_motion(_probe)[0]
		if clearance<1.0: top = low.y+_probe.motion.y*clearance-0.01
	if _head_drop.x>0.0:
		_head_drop = spring(_head_drop.x,_head_drop.y,0.0,26.0,dt)
		if _head_drop.x<0.00001: _head_drop = Vector2.ZERO
	var required := maxf(0.0,eye_origin.y-top)
	if required>=_head_drop.x:
		_head_drop = Vector2(required,0.0)
	var available := maxf(0.0,eye_origin.y-render_body_position.y-crouch_height)
	eye_origin.y -= maxf(required,minf(available,_head_drop.x))
	return top

func sweep(space: PhysicsDirectSpaceState3D, offset: Vector3, travel: Vector3,
		right: Vector3, dt: float) -> float:
	_probe.transform = Transform3D(Basis.IDENTITY,eye_origin)
	_probe.motion = offset
	var safe := space.cast_motion(_probe)[0]
	var goal := safe
	# A shoulder boom can lose half its travel in one frame when a strafe
	# crosses the edge of cover. Ease in before reaching that edge. The real
	# sweep remains the final hard limit even when the player suddenly turns.
	var cross_speed := absf(travel.dot(right))
	if cross_speed>1.5:
		var ahead := (travel*0.13).limit_length(1.72)
		_probe.transform = Transform3D(Basis.IDENTITY,eye_origin+ahead)
		goal = minf(goal,space.cast_motion(_probe)[0])
	if safe<=_reach and safe<1.0:
		_reach = safe
		_reach_velocity = 0.0
		_release_delay = 0.035
	else:
		# A seam or a single clear frame should not fling the boom out and back.
		var closer := goal<_reach
		var free_time := dt if closer else maxf(0.0,dt-_release_delay)
		_release_delay = maxf(0.0,_release_delay-dt)
		var retract_rate := maxf(34.0,travel.length()*4.2)
		var response := spring(_reach,_reach_velocity,goal,retract_rate if closer else 19.0,free_time)
		# Rate limit the forecast only. The measured contact always wins.
		var limit := 29.0/maxf(0.1,offset.length())
		_reach = clampf(maxf(response.x,_reach-limit*free_time),0.0,safe)
		_reach_velocity = maxf(response.y,-limit) if _reach<safe else 0.0
	return _reach
