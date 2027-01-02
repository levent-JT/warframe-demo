extends RefCounted

# Each wardrobe has its own material passes. Query static arena boxes once per
# physics step, then build the constraints in the interpolated model frame.
# A finite face, rather than an infinite plane, lets hair pass over a crate.
const LIMIT := 4
const MAX_HITS := 32
const RANGE := 1.32
var _query := PhysicsShapeQueryParameters3D.new()
var _boxes: Array[AABB] = []
var _pending_count := -1
# Contact probes iterate the full typed array. Keep exact-length front/back
# snapshots for each possible hit count, with no trailing dummy boxes.
var _snapshots: Array[Array] = []
var _bank := 0
var _next_limits := PackedVector4Array()
var _passes: Array[ShaderMaterial] = []
var _flutter := Vector4.ZERO
var limits := PackedVector4Array()
# The physics parent can already have moved when a replay reads the last
# visible pose. Keep world boxes and render transform paired with its limits.
var render_boxes: Array[AABB] = []
var render_pose := Transform3D.IDENTITY

func _init() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.*RANGE,2.65,2.*RANGE)
	_query.shape = shape
	_query.collision_mask = 1
	limits.resize(2*LIMIT)
	_boxes.resize(MAX_HITS)
	for i in 2*(MAX_HITS+1):
		var snapshot: Array[AABB] = []
		snapshot.resize(i >> 1)
		_snapshots.append(snapshot)
	_next_limits.resize(2*LIMIT)

func bind(model: MeshInstance3D) -> void:
	_passes.clear()
	# The outline must receive the same projection as the colour pass.
	for s in model.mesh.get_surface_count():
		var mat := model.get_active_material(s) as ShaderMaterial
		while mat:
			if _passes.has(mat): break
			if mat.shader:
				for param in mat.shader.get_shader_uniform_list():
					if param.name == "wall_limits":
						_passes.append(mat)
						break
			mat = mat.next_pass as ShaderMaterial

	_flutter = Vector4(0, 0, -1, 0)
	set_flutter(Vector4.ZERO)

func set_flutter(flow: Vector4) -> void:
	# Idle avatars should not publish phase changes every render frame.
	if flow.z <= 0.001: flow = Vector4.ZERO
	if flow == _flutter: return
	_flutter = flow
	for mat in _passes:
		mat.set_shader_parameter(&"actor_flutter", flow)

func sample(player: Node3D) -> void:
	_pending_count = 0
	_query.transform.origin = player.global_position+Vector3.UP*1.12
	for hit in player.get_world_3d().direct_space_state.intersect_shape(_query,MAX_HITS):
		var body := hit.collider as StaticBody3D
		if not body: continue
		var owner := body.shape_find_owner(hit.shape)
		var node := body.shape_owner_get_owner(owner) as CollisionShape3D
		if not node or not node.shape is BoxShape3D: continue
		# MeshBatcher uses world-aligned box colliders. The separate foot
		# probe already handles the support plane and convex ramp wedges.
		var xf := node.global_transform
		if not xf.basis.orthonormalized().is_equal_approx(Basis.IDENTITY): continue
		var size := (node.shape as BoxShape3D).size*xf.basis.get_scale()
		var box := AABB(xf.origin-size*.5,size)
		if box.end.y>player.global_position.y-.18:
			_boxes[_pending_count] = box
			_pending_count += 1

func reset() -> void:
	set_flutter(Vector4.ZERO)
	_pending_count = 0
	sync(Transform3D.IDENTITY)

func sync(xf: Transform3D) -> void:
	render_pose = xf
	# Only publish at render time. Multiple physics ticks reuse the back buffer.
	if _pending_count >= 0:
		var back: Array[AABB] = _snapshots[2*_pending_count+_bank]
		for i in _pending_count:
			back[i] = _boxes[i]
		render_boxes = back
		_bank = 1-_bank
		_pending_count = -1
	if render_boxes.is_empty() and limits[0].w==0.: return
	_next_limits.fill(Vector4.ZERO)
	var count := 0
	for box in render_boxes:
		var low := box.position-xf.origin
		var high := box.end-xf.origin
		if high.y<=0.: continue
		var radial := Vector3(clampf(0.,low.x,high.x),0.,clampf(0.,low.z,high.z))
		var distance := radial.length()
		if distance<.001 or distance>=RANGE: continue
		# At a corner the support normal rotates continuously between the
		# two sides. Keep it facing the player even through a thin barrier.
		var normal := radial/distance
		var tangent := Vector3(-normal.z,0.,normal.x)
		var centre := tangent.dot((low+high)*.5)
		var half := tangent.abs().dot(box.size)*.5
		var local := xf.basis.transposed()*normal
		var index := count
		while index>0 and _next_limits[(index-1)*2].z>distance:
			if index<LIMIT:
				_next_limits[index*2] = _next_limits[(index-1)*2]
				_next_limits[index*2+1] = _next_limits[(index-1)*2+1]
			index -= 1
		if index>=LIMIT: continue
		if absf(normal.x)>.0001 and absf(normal.z)>.0001:
			# In (normal,tangent) space each side of a convex corner is a
			# sloping line through the closest point. Neither side extends
			# the supporting diagonal across the open space beside a crate.
			_next_limits[index*2] = Vector4(local.x,local.z,distance,2.)
			_next_limits[index*2+1] = Vector4(tangent.x/normal.x,tangent.z/normal.z,low.y,high.y)
		else:
			_next_limits[index*2] = Vector4(local.x,local.z,distance,1.)
			_next_limits[index*2+1] = Vector4(centre-half,centre+half,low.y,high.y)
		count = mini(count+1,LIMIT)
	if _next_limits==limits: return
	var old_limits := limits
	limits = _next_limits
	_next_limits = old_limits
	for mat in _passes:
		mat.set_shader_parameter(&"wall_limits",limits)
