extends SceneTree

# Two intersecting static faces, a low crate and a thin divider, at the
# player capsule radius. Sweep the real skinned wardrobe through the corner.
const Rig = preload("res://scripts/characters/runner_rig.gd")
const Contacts = preload("gpu_contacts.gd")
var failures := 0
var rig := Rig.new()
var gpu := Contacts.new()

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _box(centre: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.position = centre
	body.add_child(shape)
	root.add_child(body)

func _run() -> void:
	if not gpu.start():
		quit(1)
		return
	_box(Vector3(0,-.1,0),Vector3(12,.2,12))
	_box(Vector3(.45,1.3,0),Vector3(.06,2.6,5))
	_box(Vector3(0,1.3,.67),Vector3(5,2.6,.5))
	_box(Vector3(-.62,.38,0),Vector3(.4,.76,1.4))
	_box(Vector3(6.65,.5,6.65),Vector3(.7,1.,.7))
	_box(Vector3(10.45,.65,10.),Vector3(.06,2.1,2.))
	root.add_child(rig)
	rig.setup()
	await physics_frame
	await physics_frame
	await _check_render_pass()
	var ids := ["aha","jifeng","qizou","lanxi","feijin","yetang","keqing","nahida"]
	if OS.get_cmdline_user_args().size(): ids.assign(OS.get_cmdline_user_args())
	for id in ids:
		rig.choose(id)
		var actor := rig.costume
		if not actor:
			_check(false,"Unsupported wardrobe "+id)
			continue
		rig.reset_motion()
		rig.position = Vector3.ZERO
		actor.obstacles.sample(rig)
		actor.obstacles.sync(rig.global_transform)
		var limits := actor.obstacles.limits
		_check(limits[4].w==1. and limits[6].w==0.,"Expected exactly three walls")
		_check(is_equal_approx(limits[0].z,.42),"Missing the near surface of a thin wall")
		_check(actor.obstacles._passes.size()>0,"No live material received wall data")
		for mat in actor.obstacles._passes:
			_check(mat.get_shader_parameter("wall_limits")==limits,"Lost contact data on a material")
		if id=="nahida":
			var other := Rig.new()
			root.add_child(other)
			other.setup()
			other.choose(id)
			for mat in other.costume.obstacles._passes:
				_check(not actor.obstacles._passes.has(mat),"Wall data shared across instances")
			other.free()
		var samples := _vertices(actor.model.mesh)
		print(id," moving samples per frame ",samples.size()," material passes ",actor.obstacles._passes.size())
		var dt := 1./60.
		for frame in 132:
			var yaw := 2.4*sin(frame*.052)
			var speed := Vector3(0.,0.,-13.)*sin(frame*.092)
			rig.dive = smoothstep(16,32,frame)*(1.-smoothstep(47,60,frame))
			rig.roll = smoothstep(74,108,frame)
			rig.pose(dt,yaw,.15,speed,"carbine",0.)
			actor.follow(rig.skeleton,rig.weapon,rig._grip_anchor,dt,speed,yaw,"carbine")
			gpu.frame(actor)
			for v in samples:
				var p := Vector3.ZERO
				for k in 4:
					if v[2][k]>0.:
						p += (actor.skin_pose[v[1][k]]*v[0])*v[2][k]
				gpu.sample(p,v[3])
		# A teleport, a camera cut or a respawn must discard old faces.
		rig.position = Vector3(4,0,4)
		actor.obstacles.sample(rig)
		actor.obstacles.sync(rig.global_transform)
		_check(actor.obstacles.limits[0].w==0.,"Stale wall after leaving the corner")
		for mat in actor.obstacles._passes:
			_check(mat.get_shader_parameter("wall_limits")==actor.obstacles.limits,"Stale wall on material")
		# Near the convex corner the diagonal support plane alone would
		# wrongly move the first two points. The third clears the lid.
		rig.transform = Transform3D(Basis.IDENTITY,Vector3(6,0,6))
		actor.obstacles.sample(rig)
		actor.obstacles.sync(rig.global_transform)
		_check(actor.obstacles.limits[0].w==2.,"No convex corner constraint")
		gpu.frame(actor)
		for point in [Vector3(.6,.3,.1),Vector3(.1,.3,.6),Vector3(.61,1.2,.6)]:
			gpu.sample(point,Vector4(0,0,2,0))
		gpu.sample(Vector3(.51,.38,.56),Vector4(0,0,1,0))
		# Half-weight seam on a 30 degree slope. A horizontal correction
		# must neither bury the vertex nor send it back through the thin wall.
		rig.position = Vector3(10,0,10)
		actor.obstacles.sample(rig)
		actor.obstacles.sync(rig.global_transform)
		actor.model.set_instance_shader_parameter(&"floor_axis",Vector3(.5,sqrt(.75),0.))
		gpu.frame(actor)
		gpu.sample(Vector3(.51,-.265,0.),Vector4(0,.5,1,0))
		gpu.flush()
	_check(gpu.finish(),"Unresolved garment contacts")
	_check(gpu.totals[17]>0,"No cloth crossed a test face in the control run")
	print("Wall failures ",failures)
	quit(1 if failures else 0)

# The compute test below measures the contact equations. Also read the
# actual mobile colour pass once, so missing or mistyped uniforms fail.
func _check_render_pass() -> void:
	rig.visible = false
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.
	camera.position = Vector3(.34,1.,2.)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	root.add_child(camera)
	camera.current = true
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(.1,.8,0),Vector3(.6,.8,0),Vector3(.6,1.2,0),Vector3(.1,1.2,0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE,Color.WHITE])
	a[Mesh.ARRAY_CUSTOM1] = PackedFloat32Array([0,0,1,0,0,0,1,0,0,0,1,0,0,0,1,0])
	var patch := MeshInstance3D.new()
	var plane := ArrayMesh.new()
	plane.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	patch.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/atelier.gdshader")
	patch.set_surface_override_material(0,mat)
	root.add_child(patch)
	patch.set_instance_shader_parameter("outfit_left",Vector4(0,0,0,.098))
	patch.set_instance_shader_parameter("floor_axis",Vector3.UP)
	var bounds := preload("res://scripts/characters/garment_obstacles.gd").new()
	bounds.bind(patch)
	bounds.sample(patch)
	for endpoint: float in [.60,.408,.60]:
		if endpoint<.5: bounds.sync(patch.global_transform)
		elif bounds.limits[0].w>0.: bounds.reset()
		await RenderingServer.frame_post_draw
		var pixels := root.get_texture().get_image()
		var right := -1
		for x in pixels.get_width():
			if pixels.get_pixel(x,pixels.get_height()/2).r>.25: right=x
		var expected := camera.unproject_position(Vector3(endpoint,1.,0.)).x
		expected *= pixels.get_width()/root.get_visible_rect().size.x
		print("Colour pass right edge ",right," expected ",expected)
		_check(absf(right+.5-expected)<2.,"Wall projection failed in the colour pass")
	camera.free()
	patch.free()
	rig.visible = true

func _vertices(mesh: ArrayMesh) -> Array:
	var samples := []
	for s in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(s)
		var masks: PackedFloat32Array = data[Mesh.ARRAY_CUSTOM1]
		var seen := {}
		for i in data[Mesh.ARRAY_INDEX]:
			if i%37!=0 or seen.has(i): continue
			seen[i] = true
			var offset: int = 4*i
			if masks[offset+2]<.001 or masks[offset+3]>.5: continue
			samples.append([data[0][i],data[Mesh.ARRAY_BONES].slice(offset,offset+4),
				data[Mesh.ARRAY_WEIGHTS].slice(offset,offset+4),
				Vector4(masks[offset],masks[offset+1],masks[offset+2],masks[offset+3])])
	return samples
