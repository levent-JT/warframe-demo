extends MultiMeshInstance3D

# Only the immutable link and ferrule meshes are shared. Each wielder owns
# its curve, independent of the combat cone or the other camera's visibility.
const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Arsenal = preload("res://scripts/weapons/geometry/melee_arsenal.gd")
const COUNT := 32
const STEP := .069
const START := Vector3(0,0,-.2)
static var _link_mesh: ArrayMesh
static var _tip_mesh: ArrayMesh
var _tip: MeshInstance3D
var _tip_scale := .64
var _subdivisions := 1
var _unroll := 0.
var _bend := 0.
var _clock := 0.

static func supports(mesh: Mesh, desc: Dictionary) -> bool:
	return mesh != null and (not desc.get("mesh_script","") or mesh.has_meta(&"whip_parts"))

func mount(handle: MeshInstance3D) -> void:
	var parts: Array = handle.mesh.get_meta(&"whip_parts",[])
	_tip_scale = clampf(handle.mesh.get_meta(&"whip_tip_scale",.64),.1,1.)
	_subdivisions = clampi(handle.mesh.get_meta(&"whip_subdivisions",1),1,4)
	if parts.is_empty() and not _link_mesh:
		var link := C.new()
		P.tube(link,C.BLACK,0,-72,3,9.,10.)
		P.tube(link,C.IRON,0,-61,-11,13.,15.)
		P.tube(link,Arsenal.VIOLET,0,-54,-18,14.4,15.6)
		P.tube(link,C.GOLD,0,-16,-10,15.7)
		P.tube(link,C.GLOW,0,-61,-58,13.5)
		_link_mesh = link.commit_mesh()
		var cap := C.new()
		P.tube(cap,C.GOLD,0,-25,5,23.,15.)
		P.tube(cap,Arsenal.VIOLET,0,-77,-24,17.,23.)
		P.tube(cap,Arsenal.SILVER,0,-152,-76,.2,17.)
		_tip_mesh = cap.commit_mesh()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _link_mesh if parts.is_empty() else parts[0]
	multimesh.instance_count = COUNT * _subdivisions
	_tip = MeshInstance3D.new()
	_tip.mesh = _tip_mesh if parts.is_empty() else parts[1]
	add_child(_tip)
	handle.add_child(self)
	layers = handle.layers
	_tip.layers = layers
	material_override = handle.material_override
	_tip.material_override = material_override
	_curve()

func update_motion(player: PlayerController, dt: float, preview := false) -> void:
	advance(player,dt,preview)
	_curve()

func advance(player: PlayerController, dt: float, preview: bool) -> void:
	var target := 0.
	var bend := 0.
	_clock = fmod(_clock+dt,TAU)
	if not preview and player.active_weapon == "blade" and player.combat != "NONE":
		var phase := clampf(player.combat_timer/maxf(.001,player.combat_duration),0.,1.)
		var strike := float(WeaponSpecs.get_melee_stats(player.selected_melee).get("hit_phase",.39))
		var side := -1. if player.combat in ["MELEE_2","MELEE_AIR_2"] else 1.
		target = smoothstep(.01,strike*.83,phase) - smoothstep(.54,.96,phase)
		bend = side*sin(TAU*phase)*target
		if player.combat == "MELEE_SLAM_DIVE":
			target = smoothstep(0.,player.combat_sys.melee.slam_windup_duration,player.combat_timer)
		elif player.combat == "MELEE_SLAM_RECOVERY":
			target = 0.
	_unroll = lerpf(_unroll,target,1.-exp(-dt*(55. if target>_unroll else 22.)))
	_bend = lerpf(_bend,bend,1.-exp(-dt*38.))

# Evaluate after fitting the handle to the avatar and before publishing
# this frame's tip to the clothing shader.
func fit_handle(handle: MeshInstance3D, floor_plane: Plane) -> void:
	_curve(handle.transform.affine_inverse()*floor_plane if floor_plane.normal!=Vector3.ZERO else Plane())
	handle.set_meta(&"flex_tip",tip_position())

func _curve(floor_local := Plane()) -> void:
	var point := START
	var axis := Basis.IDENTITY
	var steps := COUNT * _subdivisions
	for i in steps:
		var t := (i+.5)/steps
		# Release the loop from the grip outwards. The tip lags behind
		# the handle, with constant link spacing even during cancellation.
		var coil := maxf(0.,t-.14-_unroll*.86)
		var curl := coil*7.36 + sin(coil*12.4)*.22 + coil*.32*sin(_clock*2.-t*3.)
		var sway := (.12+.06*sin(_clock*3.+t*4.))*(1.-_unroll) + _bend*(t*t-.15)
		var tangent := Vector3(sway,-sin(curl),-cos(curl)).normalized()
		# Bend the remaining links along the support plane. Include the
		# ferrule in the last segment and preserve the actual link length.
		if floor_local.normal != Vector3.ZERO:
			var up := floor_local.normal
			var span := STEP/_subdivisions + (.152 if i==steps-1 else 0.)
			var gap := maxf(0.,floor_local.distance_to(point))
			var down := -tangent.dot(up)
			if down>0. and gap<down*(span+.16):
				var along := tangent.slide(up)
				if along.length_squared()<.0001:
					along = (Vector3.UP if absf(up.y)<.8 else Vector3.FORWARD).slide(up)
				var drop := minf(down,gap/(span+.16))
				tangent = along.normalized()*sqrt(1.-drop*drop)-up*drop
		var reference := Vector3.RIGHT if absf(tangent.x)<.999 else Vector3.UP
		axis = Basis.looking_at(tangent,reference) * Basis(Vector3.BACK,-PI*.5)
		var width := lerpf(1.,_tip_scale,t)
		multimesh.set_instance_transform(i,Transform3D(axis * Basis.from_scale(Vector3(width,width,1)),point))
		point += tangent*(STEP/_subdivisions)
	_tip.transform = Transform3D(axis,point)

func tip_position() -> Vector3:
	return _tip.transform * Vector3(0,0,-.152)
