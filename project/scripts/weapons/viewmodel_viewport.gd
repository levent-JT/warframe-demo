extends CanvasLayer

var camera: Camera3D
var viewport_3d: SubViewport

func setup(player: PlayerController) -> void:
	# Keep the gun pass independent of arena geometry and cascaded world shadows,
	# with crisp Forward+ studio IBL reflections and Layer-2 key/rim lighting.
	layer = 1

	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)

	viewport_3d = SubViewport.new()
	viewport_3d.transparent_bg = true
	viewport_3d.own_world_3d = true
	svc.add_child(viewport_3d)

	camera = Camera3D.new()
	camera.cull_mask = 2
	camera.fov = ViewmodelRig.VIEW_FOV
	camera.near = 0.02
	camera.far = 8.0
	viewport_3d.add_child(camera)
	player.viewmodel.reparent(camera,false)

	var vm_sky := Sky.new()
	var vm_sky_mat := ProceduralSkyMaterial.new()
	vm_sky_mat.sky_top_color = Color(0.26, 0.56, 0.92)
	vm_sky_mat.sky_horizon_color = Color(0.84, 0.91, 0.98)
	vm_sky_mat.ground_bottom_color = Color(0.24, 0.28, 0.34)
	vm_sky_mat.ground_horizon_color = Color(0.64, 0.70, 0.78)
	vm_sky_mat.sun_angle_max = 22.0
	vm_sky.sky_material = vm_sky_mat
	vm_sky.radiance_size = Sky.RADIANCE_SIZE_128

	var studio := Environment.new()
	studio.background_mode = Environment.BG_COLOR
	studio.background_color = Color(0.0, 0.0, 0.0, 0.0)
	studio.sky = vm_sky
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	studio.ambient_light_sky_contribution = 0.78
	studio.ambient_light_color = Color("d1e1f8")
	studio.ambient_light_energy = 0.64
	studio.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	studio.tonemap_mode = Environment.TONE_MAPPER_ACES
	studio.tonemap_exposure = 0.94
	studio.glow_enabled = false
	camera.environment = studio

	var vm_key := DirectionalLight3D.new()
	vm_key.name = "VmStudioKey"
	vm_key.light_cull_mask = 2
	vm_key.light_color = Color(1.0, 0.97, 0.92)
	vm_key.light_energy = 0.85
	vm_key.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	vm_key.shadow_enabled = false
	camera.add_child(vm_key)

	var vm_rim := DirectionalLight3D.new()
	vm_rim.name = "VmStudioRim"
	vm_rim.light_cull_mask = 2
	vm_rim.light_color = Color(0.78, 0.88, 1.0)
	vm_rim.light_energy = 0.34
	vm_rim.rotation_degrees = Vector3(-18.0, -142.0, 0.0)
	vm_rim.shadow_enabled = false
	camera.add_child(vm_rim)
