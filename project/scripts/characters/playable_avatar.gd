extends Node3D

const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Fabric = preload("res://scripts/characters/fabric_motion.gd")
const Plan = preload("res://scripts/characters/body_plan.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Materials = preload("res://scripts/characters/avatar_material_library.gd")
const IDS := Roster.NAMES
var profile: Layout
var cloth := Fabric.new()
var obstacles := preload("res://scripts/characters/garment_obstacles.gd").new()
var skin_rig := Skeleton3D.new()
var model := MeshInstance3D.new()
var body: Array[Transform3D] = []
var skin_pose: Array[Transform3D] = []
var _source: Array[Transform3D] = []
var _face: Array[ShaderMaterial] = []
var _acting: Array[ShaderMaterial] = []
var _focus := 0.0
var listen := 0.0
var focus_target := 0.0
var _id := ""
var _fine := false
var _leg_scale := 1.0
var _hand_scale := 1.0
var _flex := 1.0
var reload_weight := 0.
var wall_brace := 0.
var free_arm := 0.
var _fired_weapon := ""
var _trigger_age := 1.
var _trigger_pressure := 0.
var ground := 0.0
var floor_up := Vector3.UP
var _soles: Array[PackedVector3Array] = []
var _crown := PackedVector3Array()
var _support := 0.0
var _flutter_phase := 0.0
var _flutter_amp := 0.0
var _flutter_dir := Vector2(0.0, 1.0)
var blink := 0.0
var _next_blink := 2.7

func build(id: String,detail: bool) -> void:
	_id = id
	profile = Layout.new(id)
	cloth.setup(profile)
	_leg_scale = (profile.lengths.x+profile.lengths.y)/(Plan.THIGH+Plan.CALF)
	_hand_scale = profile.arm_scale
	add_child(skin_rig)
	var bindings := Skin.new()
	for i in profile.names.size():
		skin_rig.add_bone(profile.names[i])
		# A palette of independent model-to-pose matrices, all in the
		# runner's local frame. No inherited scale on the weapon or camera.
		bindings.add_bind(i,Transform3D.IDENTITY)
		skin_pose.append(Transform3D.IDENTITY)
		if i<15:
			body.append(Transform3D.IDENTITY)
			_source.append(Transform3D.IDENTITY)
	set_detail(detail)
	model.layers |= 4
	model.skin = bindings
	model.custom_aabb = AABB(Vector3(-1.7,-0.6,-1.7),Vector3(3.4,3.5,3.4))
	skin_rig.add_child(model)
	model.skeleton = NodePath("..")
	Materials.apply(model,id,profile.small,_acting,_face,obstacles)

func set_detail(detail: bool) -> void:
	if model.mesh and detail==_fine: return
	_fine = detail
	var suffix := "_detail" if detail else "_play"
	model.mesh = load("res://assets/models/"+_id+suffix+".res")
	_soles.clear()
	if model.mesh:
		for side in 2: _soles.append(model.mesh.get_meta("boot_support_%d"%side,PackedVector3Array()))
		_crown = model.mesh.get_meta("head_support",PackedVector3Array())
	else:
		_crown = PackedVector3Array()

func _joint(i: int,point: Vector3) -> void:
	var axis := _source[i].basis
	body[i] = Transform3D(axis,point)
	var scale_factor := profile.scale*profile.head_scale if i==2 else profile.scale
	var basis_map := (axis*profile.rest_axis[i]).scaled(Vector3.ONE*scale_factor)
	skin_pose[i] = Transform3D(basis_map,point-basis_map*profile.pivots[i])

func _shoe_lift(side: int,axis: Basis,foot: Vector3) -> Vector3:
	if side >= _soles.size() or floor_up.dot(foot)>ground+.235: return Vector3.ZERO
	var i := 5+side*6
	var up := (axis*profile.rest_axis[i]).transposed()*floor_up*profile.scale
	var offset := ground+.0013-floor_up.dot(foot)+up.dot(profile.pivots[i])
	var depth := 0.
	for point in _soles[side]:
		depth = maxf(depth,offset-up.dot(point))
	return floor_up*minf(depth,.031)

# The motion rig's stock anchor sits inside the grip. The skinned wrist
# rests behind and to the right of it, with room for the palm and thumb.
func grip_point(handle: Vector3,gun_id: String) -> Vector3:
	if gun_id=="blade": return handle
	var socket := Vector3(.025,-.002,.047) if profile.small else Vector3(.038,-.003,.063)
	if gun_id not in WeaponSpecs.GUN_SPECS:
		socket.z += .007
		socket.y -= .006
	return handle-Vector3(.009,0,.072)+socket/_hand_scale

func trigger(id: String) -> void:
	_trigger_age = 0.
	_fired_weapon = id

func follow(driver: Skeleton3D,gun: MeshInstance3D,handle: Vector3,dt: float,velocity: Vector3,yaw: float,gun_id: String) -> void:
	for i in 15:
		_source[i] = driver.get_bone_global_pose(i)
	var pelvis := _source[0].origin
	pelvis = (pelvis-Vector3.UP*Plan.ANKLE)*_leg_scale+Vector3.UP*profile.lengths.z
	_joint(0,pelvis)
	var spine_factor := (profile.pivots[1].y-profile.pivots[0].y)*profile.scale/Plan.SPINE
	_joint(1,pelvis+(_source[1].origin-_source[0].origin)*spine_factor)
	_joint(2,skin_pose[1]*profile.pivots[2])
	# A lowered rifle needs clearance around the wider skirt, especially
	# on the shorter build. Move the two grip points together, prior to IK.
	var local_grip := _source[1].basis.inverse()*(_source[14].origin-_source[12].origin)
	var low := smoothstep(0.135,0.346,-local_grip.y)
	var offset := Vector3(0.108,0.092,-0.060) if profile.small else Vector3(0.071,0.059,-0.042)
	var carry := body[1].basis*offset*low
	var socket := grip_point(handle,gun_id)
	var wrist_offset := gun.basis.orthonormalized()*(socket-handle)*_hand_scale
	for side in 2:
		var i := 3+side*6
		var leg := skin_pose[0]*profile.pivots[i]
		var knee := leg-_source[i].basis.y*profile.lengths.x
		var foot := knee-_source[i+1].basis.y*profile.lengths.y
		# Different femur/tibia ratios must not push a planted foot underground.
		var height := (_source[i+2].origin.y-Plan.ANKLE)*_leg_scale+profile.lengths.z
		var delta := clampf(height-foot.y,-0.045,0.045)*(1.0-smoothstep(0.12,0.32,height))
		delta += (0.006 if profile.small else 0.003)*(1.0-smoothstep(0.12,0.26,height))
		foot.y += delta
		# Keep the horizontal distance travelled by the planted boot in
		# world metres. Simply scaling the stride causes skating on short legs.
		var target := _source[i+2].origin
		var stretch := Vector3(target.x-foot.x,0,target.z-foot.z)
		var plant := 1.0-smoothstep(0.108,0.259,target.y)
		plant *= smoothstep(0.42,0.74,_source[0].origin.y)
		foot += stretch.limit_length(0.116)*plant
		foot += _shoe_lift(side,_source[i+2].basis,foot)
		# Analytical 2-bone leg IK re-solve preserves exact femur & tibia lengths
		# across floor lifts and stride anchoring (zero knee shear or bone stretch!).
		var leg_a := profile.lengths.x
		var leg_b := profile.lengths.y
		var leg_dir := leg.direction_to(foot)
		if leg_dir.is_zero_approx(): leg_dir = Vector3.DOWN
		var leg_limit := leg_a + leg_b - 0.001
		var leg_soften := 0.014 * _leg_scale
		var leg_len := maxf(absf(leg_a - leg_b) + 0.02, leg.distance_to(foot))
		if leg_len > leg_limit - leg_soften:
			leg_len = leg_limit - leg_soften * exp((leg_limit - leg_soften - leg_len) / leg_soften)
		var drv_in := _source[i].origin.direction_to(_source[i+2].origin)
		if drv_in.is_zero_approx(): drv_in = Vector3.DOWN
		var drv_knee_dir := (_source[i+1].origin - _source[i].origin).slide(drv_in)
		if drv_knee_dir.length_squared() < 0.00001:
			drv_knee_dir = (-_source[i].basis.z).slide(drv_in)
		var knee_plane := (Quaternion(drv_in, leg_dir) * drv_knee_dir.normalized()).slide(leg_dir).normalized()
		if knee_plane.is_zero_approx():
			knee_plane = (-_source[i].basis.z).slide(leg_dir).normalized()
		var leg_along := (leg_len * leg_len + leg_a * leg_a - leg_b * leg_b) / (2.0 * leg_len)
		knee = leg + leg_dir * leg_along + knee_plane * sqrt(maxf(0.0, leg_a * leg_a - leg_along * leg_along))
		foot = leg + leg_dir * leg_len
		_align(i,leg,knee)
		_align(i+1,knee,foot)
		_joint(i,leg)
		_joint(i+1,knee)
		_joint(i+2,foot)
		var arm := skin_pose[1]*profile.pivots[i+3]
		# Translate both grip targets relative to the dominant shoulder.
		var anchor := skin_pose[1]*profile.pivots[12]
		var wrist := anchor+(_source[i+5].origin-_source[12].origin)*_hand_scale
		var elbow := arm+(_source[i+4].origin-_source[i+3].origin)*_hand_scale
		var hold := 1.0 if side==1 else (1.0-smoothstep(0.23,0.53,_source[8].origin.distance_to(gun.position)))*(1.0-wall_brace)*(1.0-free_arm)
		var relaxed := arm+(_source[i+5].origin-_source[i+3].origin)*_hand_scale
		wrist = relaxed.lerp(wrist+carry,hold)
		if side==1: wrist += wrist_offset
		if side==0 and listen>0.:
			# Touch the earpiece in head space. The palm arcs outside the
			# rifle as the forearm folds and the wrist turns in.
			var target_hand := skin_pose[2]*Vector3(.173,1.272,.073)
			wrist = wrist.lerp(target_hand,listen)
			wrist += Vector3(-.117,.031,-.075)*sin(PI*listen)
			var facing := Basis.looking_at(Vector3(.164,.85,.49),Vector3.BACK)
			_source[8].basis = _source[8].basis.slerp(body[2].basis*facing,listen)
		if hold>0.0 or (side==0 and listen>0.):
			var reach := arm.distance_to(wrist)
			var dir := arm.direction_to(wrist)
			var a := Plan.ARM*_hand_scale
			var b := Plan.FOREARM*_hand_scale
			var limit := a+b-0.001
			var soften := 0.029*maxf(hold,listen)
			var length := maxf(0.05,reach)
			if length>limit-soften:
				length = limit-soften*exp((limit-soften-length)/soften)
			# Parallel-transport the driver's elbow plane to the new target.
			var incoming := _source[i+3].origin.direction_to(_source[i+5].origin)
			var axis := (elbow-arm).slide(incoming).normalized()
			if axis.is_zero_approx(): axis = _source[i+3].basis.z.slide(incoming).normalized()
			axis = Quaternion(incoming,dir)*axis
			if side==0 and not WeaponSpecs.is_melee(gun_id):
				# Narrower character shoulders pull the left elbow closer to the magwell.
				# Bias the elbow plane gently outward-left and downward without moving the wrist.
				var gun_frame := gun.basis.orthonormalized()
				var clear_dir := (-gun_frame.x*0.80-gun_frame.y*0.60-gun_frame.z*0.10).slide(dir)
				if clear_dir.length_squared()>0.02:
					var clear_unit := clear_dir.normalized()
					if axis.dot(clear_unit)>-0.7:
						var clear_w := 0.44*hold*(1.0-listen)*(1.0-reload_weight)*smoothstep(0.15,0.45,clear_dir.length())
						axis = axis.lerp(clear_unit,clear_w).normalized()
			if side==0 and listen>0.:
				var hint := Vector3(-.47,-.75,-.38).slide(dir).normalized()
				axis = axis.slerp(hint,listen).normalized()
			var along := (length*length+a*a-b*b)/(2.0*length)
			elbow = arm+dir*along+axis*sqrt(maxf(0.0,a*a-along*along))
			wrist = arm+dir*length
			_align(i+3,arm,elbow)
			_align(i+4,elbow,wrist)
		_joint(i+3,arm)
		_joint(i+4,elbow)
		_joint(i+5,wrist)
	gun.basis = gun.basis.orthonormalized().scaled(Vector3.ONE*_hand_scale)
	gun.position = body[14].origin-gun.basis*socket
	var release := smoothstep(0.15,0.36,body[8].origin.distance_to(gun.position))
	# The support hand opens while leaving the foregrip, then closes
	# around the magazine. Repeated shots hold the trigger under load.
	var transfer := 4.*reload_weight*(1.-reload_weight)
	var opening := maxf(.69*release,.53*transfer)
	_flex = lerpf(_flex,1.-opening,1.0-exp(-23*dt))
	if gun_id!=_fired_weapon: _trigger_age = 1.
	var load := 1.-smoothstep(.048,.135,_trigger_age)
	_trigger_pressure = lerpf(_trigger_pressure,load,1.-exp(-82.*dt))
	_trigger_age = minf(1.,_trigger_age+dt)
	_curl(0,lerpf(_flex,.112,listen),.82)
	var finger := .27+.09*focus_target+.155*_trigger_pressure-.12*reload_weight
	if gun_id not in WeaponSpecs.GUN_SPECS: finger += .11
	_curl(1,.987+.022*_trigger_pressure,.9 if WeaponSpecs.is_melee(gun_id) else finger)
	_clear_floor(dt,gun)
	cloth.update(dt,velocity,yaw,body,skin_pose,floor_up,ground)
	# Drive GPU vertex-level high-frequency silk & hair-tip micro-flutter (locked across Main + Outline + Rim!)
	var local_air := Basis(Vector3.UP, -yaw) * (cloth.world_wind - velocity)
	if cloth.xpbd and cloth.xpbd._gust_timer > 0.0:
		local_air += cloth.xpbd.gust_vel * 0.55
	var air_spd := local_air.length()
	var target_amp := smoothstep(1.2, 14.5, air_spd)
	_flutter_amp = lerpf(_flutter_amp, target_amp, 1.0 - exp(-10.0 * dt))
	_flutter_phase = fposmod(_flutter_phase + dt * (5.2 + _flutter_amp * 14.5), TAU * 64.0)
	var xz := Vector2(local_air.x, local_air.z)
	if xz.length_squared() > 0.04:
		_flutter_dir = _flutter_dir.lerp(xz.normalized(), 1.0 - exp(-12.0 * dt)).normalized()
	RenderingServer.global_shader_parameter_set(&"cloth_flutter", Vector4(_flutter_dir.x, _flutter_dir.y, _flutter_amp, _flutter_phase))
	for i in skin_pose.size():
		skin_rig.set_bone_pose(i,skin_pose[i])
	_contact(gun,gun_id)
	if not _acting.is_empty(): _expression(dt)
	for mat in _face:
		mat.set_shader_parameter("face_direction",-(global_basis*body[2].basis.z))

func _expression(dt: float) -> void:
	# A quick tightening on impact and a slower release once the rifle drops.
	_focus = lerpf(_focus,focus_target,1.-exp((-19. if focus_target>_focus else -6.5)*dt))
	var phase := fmod(cloth.age,8.3)
	var glance := smoothstep(2.74,3.32,phase)*(1.-smoothstep(4.1,5.12,phase))
	var rest := 1.-smoothstep(0.25,3.9,cloth.last_speed.length())
	var ease := (1.-_focus)*rest
	var smile := (0.72 if _id=="aha" else 0.29) + glance*.46 + sin(cloth.age*2.38)*.08
	var lift := ease*(.19+.54*glance)
	var state := Vector4(smile*ease-.62*_focus,_focus,lift,profile.scale*profile.head_scale)
	for mat in _acting:
		mat.set_shader_parameter("expression",state)

func _curl(side: int,amount: float,index_flex: float) -> void:
	var hand := 8+side*6
	for digit in 2:
		var parent := skin_pose[hand]
		for j in 2:
			var i := profile.names.size()-8+side*4+digit*2+j
			var pin := profile.pivots[i]
			var angle := (1.08+0.97*j)*amount*(side*2.0-1.0)
			if digit==1: angle *= index_flex
			var axis := body[hand].basis*Basis(Vector3.UP,angle)*profile.rest_axis[hand]
			axis = axis.scaled(Vector3.ONE*profile.scale)
			skin_pose[i] = Transform3D(axis,parent*pin-axis*pin)
			parent = skin_pose[i]

func _align(i: int,a: Vector3,b: Vector3) -> void:
	var axis := _source[i].basis
	if not a.is_equal_approx(b):
		_source[i].basis = Basis(Quaternion(-axis.y,a.direction_to(b)))*axis

func reset_motion() -> void:
	cloth.reset()
	obstacles.reset()
	_next_blink = 2.7
	blink = 0.
	_focus = 0.
	focus_target = 0.
	listen = 0.
	reload_weight = 0.
	wall_brace = 0.
	free_arm = 0.
	_fired_weapon = ""
	_trigger_age = 1.
	_trigger_pressure = 0.
	_support = 0.0
	_flutter_phase = 0.0
	_flutter_amp = 0.0
	_flutter_dir = Vector2(0.0, 1.0)
	RenderingServer.global_shader_parameter_set(&"cloth_flutter", Vector4.ZERO)
	_flex = 1.0

# The motion driver's head pivot sits inside its helmet, while a skinned
# head pivots at the neck. Resolve the crown after retargeting a ground roll.
func _clear_floor(dt: float,gun: MeshInstance3D) -> void:
	var crown := body[2]*(Vector3(0,0.143,-0.002)*profile.head_scale)
	var depth := ground + (0.155 if profile.small else 0.178*profile.head_scale) - floor_up.dot(crown)
	if not _crown.is_empty():
		var direction := skin_pose[2].basis.transposed()*floor_up
		var offset := ground+.005-floor_up.dot(skin_pose[2].origin)
		for point in _crown:
			depth = maxf(depth,offset-direction.dot(point))
	elif profile.small:
		depth = maxf(depth,ground+0.10-floor_up.dot(skin_pose[2]*Vector3(0,1.306,-0.05)))
	elif _id=="keqing":
		depth += 0.008
		for side in [-1.0,1.0]:
			var pin := skin_pose[2]*Vector3(0.114*side,1.514,-0.073)
			depth = maxf(depth,ground+0.011-floor_up.dot(pin))
	var needed := clampf(depth,0.0,0.28)
	_support = maxf(needed,_support*exp(-29.0*dt))
	if _support<0.0001: return
	var lift := floor_up*_support
	for i in body.size(): body[i].origin += lift
	for i in skin_pose.size(): skin_pose[i].origin += lift
	gun.position += lift

func _endpoint(key: StringName,i: int,radius: float) -> void:
	var p := body[i].origin
	model.set_instance_shader_parameter(key,Vector4(p.x,p.y,p.z,radius))

func _contact(gun: MeshInstance3D,gun_id: String) -> void:
	obstacles.sync(global_transform)
	var is_blade := WeaponSpecs.is_melee(gun_id)
	var tip: Vector3 = WeaponSpecs.get_melee_tip_offset(gun_id) if is_blade else WeaponSpecs.get_gun_spec(gun_id).muzzle_offset
	var muzzle := gun.transform*tip
	var clearance := (0.028 if is_blade else 0.063)*_hand_scale
	model.set_instance_shader_parameter(&"weapon_tip",Vector4(muzzle.x,muzzle.y,muzzle.z,clearance))
	var left := body[3].origin
	var right := body[9].origin
	var knee_l := body[4].origin
	var knee_r := body[10].origin
	var radius := 0.091 if profile.small else 0.098
	_endpoint(&"ankle_a",5,0.070)
	_endpoint(&"ankle_b",11,0.070)
	_endpoint(&"spine_end",2,0.115 if profile.small else (0.118 if profile.wide_drape else 0.139))
	_endpoint(&"shoulder_a",6,0.073)
	_endpoint(&"shoulder_b",12,0.073)
	_endpoint(&"elbow_a",7,0.061)
	_endpoint(&"elbow_b",13,0.061)
	_endpoint(&"wrist_a",8,0.049)
	_endpoint(&"wrist_b",14,0.049)
	model.set_instance_shader_parameter(&"floor_axis",floor_up)
	model.set_instance_shader_parameter(&"outfit_left",Vector4(left.x,left.y,left.z,radius))
	model.set_instance_shader_parameter(&"outfit_right",Vector4(right.x,right.y,right.z,ground))
	# Eyes lead the idle head turn and settle back during the turn.
	# At speed both eyes stay on the line of fire.
	var gaze := 0.0
	if _id in Roster.CUSTOM:
		var phase := fmod(cloth.age,8.3)
		gaze = 0.0022*smoothstep(2.95,3.06,phase)*(1.0-smoothstep(3.25,3.62,phase))
		gaze -= 0.0015*smoothstep(4.23,4.33,phase)*(1.0-smoothstep(4.47,4.86,phase))
		gaze *= (1.-smoothstep(0.3,2.,cloth.last_speed.length()))*(1.-_focus)
	model.set_instance_shader_parameter(&"outfit_knee_r",Vector4(knee_r.x,knee_r.y,knee_r.z,gaze))
	var t := cloth.age-_next_blink
	blink = smoothstep(0.0,0.069,t)*(1.0-smoothstep(0.084,0.188,t))
	if t>0.20: _next_blink += 3.6+sin(cloth.age*1.71)*0.76
	model.set_instance_shader_parameter(&"outfit_knee_l",Vector4(knee_l.x,knee_l.y,knee_l.z,blink*profile.scale*profile.head_scale))
	var lid := (body[2].basis*Layout.TURN).get_rotation_quaternion()
	model.set_instance_shader_parameter(&"outfit_lids",Vector4(lid.x,lid.y,lid.z,lid.w))
