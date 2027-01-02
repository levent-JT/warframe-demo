class_name WeaponModelFactory
extends RefCounted

# Assembles Gen-2 multi-part articulated weapons, delegates PBR materials to
# WeaponMaterials, mounts sculpted optics/PEQ-15/hands, discovers animated sub-part
# handles (BoltCarrier, ChargingHandle, Magazine, Trigger, Pump), and configures Layer-2 lighting.

const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")
const OpticBand = preload("res://scripts/weapons/geometry/optic_band.gd")
var _mats: WeaponMaterials

static func apply_optic_frame(parent: Node3D, gun_id: String, optic_id: String, layer_mask: int, viewmodel := false) -> void:
	var frame := parent.get_node_or_null("OpticBand") as MeshInstance3D
	var scope := WeaponSpecs.is_scoped(gun_id)
	var item := Optics.get_optic("scope" if scope else "1x", optic_id)
	if item.frame == "none" or not (scope or WeaponSpecs.uses_optic_1x(gun_id)):
		if frame: frame.hide()
		return
	if not frame:
		frame = MeshInstance3D.new()
		frame.name = "OpticBand"
		frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(frame)
	var spec := WeaponSpecs.get_gun_spec(gun_id)
	var style := "full"
	if scope:
		style = "short_scope" if spec.sight.z < 0.12 else "scope"
	elif not viewmodel and not WeaponSpecs.GUN_SPECS.has(gun_id):
		# Integrated world sights use a smaller hood. Native scenes with
		# the standard mounted lens have the same footprint as the viewmodel.
		style = "compact"
		for node in parent.get_children():
			if node is Node3D and node.visible and node.has_node("MountedOptic"):
				style = "full"
				break
	frame.position = spec.sight
	if scope: frame.position.z = 0.0
	frame.scale = Vector3.ONE * (float(spec.optic_scale) if style == "full" else 1.0)
	if item.frame == "model":
		frame.mesh = item.model
		frame.material_override = null
		if style == "compact":
			frame.position += Vector3(0,-0.033,-0.004)
			frame.scale = Vector3.ONE * 0.67
	else:
		frame.mesh = OpticBand.band_mesh(style, item.frame == "twin")
		frame.material_override = OpticBand.finish(item.frame_color)
	frame.layers = layer_mask
	frame.show()


func build_all(rig: Node3D) -> Dictionary:
	_mats = WeaponMaterials.new()
	_mats.setup()

	var roots: Dictionary = {}
	var parts_by_gun: Dictionary = {}
	var laser_beams: Array[MeshInstance3D] = []
	var holo_mats: Array[ShaderMaterial] = []
	var custom_meshes: Dictionary = {}
	var glb_guns: Dictionary = {}

	for gun_id: String in WeaponSpecs.GUN_ORDER:
		var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
		var root := Node3D.new()
		root.name = gun_id.capitalize() + "Root"
		rig.add_child(root)
		roots[gun_id] = root

		# 1. Mount multi-part articulated weapon GLB or procedural mesh + skin shader
		var gun_inst: Node3D
		if WeaponSpecs.GUN_SPECS.has(gun_id):
			gun_inst = _mount_glb(root, spec.glb_path, spec.glb_scale, spec.glb_offset, spec.glb_rot_y)
			if gun_inst:
				if spec.has("atlas"):
					apply_uniform_material(gun_inst, Foundry.material_for_skin(gun_id))
				else:
					apply_material_map(gun_inst, _mats.weapon_mats)
				if spec.has("fittings"):
					var extra := MeshInstance3D.new()
					extra.name = "Fittings"
					gun_inst.add_child(extra)
					apply_fittings(extra,gun_id,WeaponSpecs.get_weapon_skin(gun_id))
				glb_guns[gun_id] = gun_inst
		else:
			var custom := MeshInstance3D.new()
			var skin_id := WeaponSpecs.get_weapon_skin(gun_id)
			# Native skins are mounted after the animator has its factory
			# baselines. Keep an actual factory fallback, not a flattened copy.
			if Foundry.uses_native_glb(gun_id,skin_id):
				skin_id = WeaponSpecs.Skins.default_skin_for_weapon(gun_id)
			custom.name = gun_id.capitalize() + "Mesh"
			custom.mesh = Foundry.new().build(gun_id, false, skin_id, true)
			custom.material_override = Foundry.material_for_skin(gun_id, skin_id, false)
			root.add_child(custom)
			custom_meshes[gun_id] = custom
			gun_inst = custom

		# 2. Mount sculpted optic (Delta Force 1x parallax shader OR Ghost Ring)
		if String(spec["optic_type"]) == "eotech":
			var hm := _mount_eotech_optic(root, spec)
			if hm != null:
				holo_mats.append(hm)
		elif spec.optic_type != "integral":
			_mount_ghost_sight(root, spec)

		# 3. Mount sleek matte charcoal AN/PEQ-15 module + matching competition accent beam
		if bool(spec["peq_enabled"]):
			var beam := _mount_peq15(root, spec)
			if beam != null:
				laser_beams.append(beam)

		# 4. Mount clean athletic tactical hands/forearms (+ Magpul shotgun pump forend)
		var grip_res := _mount_tactical_hands(root, spec)

		# 5. Discover articulated child nodes and capture their exact rest transforms
		parts_by_gun[gun_id] = _collect_articulated_parts(root, gun_inst, grip_res, spec)

	# 6. Mount procedural Melee Weapon (default: Long Dagger 长匕首) + clenched tactical hand
	var blade_root := Node3D.new()
	blade_root.name = "BladeRoot"
	rig.add_child(blade_root)
	roots["blade"] = blade_root

	var kspec: Dictionary = WeaponSpecs.KATANA_SPEC
	var mspec: Dictionary = WeaponSpecs.get_melee_stats(WeaponSpecs.DEFAULT_MELEE)
	var default_mskin := WeaponSpecs.get_weapon_skin(WeaponSpecs.DEFAULT_MELEE)
	var melee_mesh := MeshInstance3D.new()
	melee_mesh.name = "MeleeMesh"
	melee_mesh.mesh = Foundry.new().build(WeaponSpecs.DEFAULT_MELEE, false, default_mskin)
	melee_mesh.material_override = Foundry.material_for_skin(WeaponSpecs.DEFAULT_MELEE, default_mskin, false)
	melee_mesh.scale = Vector3.ONE * float(mspec.get("vm_scale", 0.84))
	melee_mesh.position = mspec.get("vm_offset", Vector3(0.0, 0.0, -0.02)) as Vector3
	blade_root.add_child(melee_mesh)

	var khand := _mount_glb(
		blade_root,
		WeaponSpecs.KATANA_HAND_GLB,
		float(kspec["hand_scale"]),
		kspec["hand_offset"] as Vector3,
		0.0
	)
	if khand != null:
		apply_material_map(khand, {"hands_pbr": _mats.hands_mat})

	# 7. Dedicated Layer-2 studio viewmodel lighting + visibility layer restriction
	_add_viewmodel_lights(rig)
	set_layer_recursive(rig, 2)

	return {
		"roots": roots,
		"blade_root": blade_root,
		"melee_mesh": melee_mesh,
		"melee_hand": khand,
		"parts": parts_by_gun,
		"katana_edge_mat": _mats.katana_edge_mat,
		"laser_beams": laser_beams,
		"holo_mats": holo_mats,
		"custom_meshes": custom_meshes,
		"glb_guns": glb_guns,
		"weapon_mats": _mats.weapon_mats,
	}


func _collect_articulated_parts(
	root: Node3D,
	gun_inst: Node3D,
	grip_res: Dictionary,
	spec: Dictionary
) -> Dictionary:
	var bolt: Node3D = gun_inst.find_child("BoltCarrier", true, false) as Node3D if gun_inst != null else null
	var ch: Node3D = gun_inst.find_child("ChargingHandle", true, false) as Node3D if gun_inst != null else null
	var mag: Node3D = gun_inst.find_child("Magazine", true, false) as Node3D if gun_inst != null else null
	var trig: Node3D = gun_inst.find_child("Trigger", true, false) as Node3D if gun_inst != null else null
	var forehand: Node3D = grip_res["forehand"] as Node3D
	var pump: Node3D = grip_res["pump"] as Node3D
	var front_grip: Vector3 = spec["front_grip"]

	return {
		"root": root,
		"body": gun_inst,
		"bolt": bolt,
		"bolt_rest": bolt.position if bolt != null else Vector3.ZERO,
		"charging_handle": ch,
		"ch_rest": ch.position if ch != null else Vector3.ZERO,
		"ch_rest_rot": ch.rotation if ch != null else Vector3.ZERO,
		"magazine": mag,
		"mag_rest": mag.position if mag != null else Vector3.ZERO,
		"mag_rest_rot": mag.rotation if mag != null else Vector3.ZERO,
		"trigger": trig,
		"trig_rest_rot": trig.rotation if trig != null else Vector3.ZERO,
		"forehand": forehand,
		"rearhand": grip_res["rearhand"],
		"forehand_rest": front_grip,
		"pump": pump,
		"pump_rest": front_grip,
	}


func _mount_glb(parent: Node3D, res_path: String, scale_f: float, offset: Vector3, rot_y: float) -> Node3D:
	var sc := load(res_path) as PackedScene
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null
	inst.rotation.y = rot_y
	inst.scale = Vector3.ONE * scale_f
	inst.position = offset
	parent.add_child(inst)
	return inst


func _mount_eotech_optic(parent: Node3D, spec: Dictionary) -> ShaderMaterial:
	var optic := _mount_glb(parent, WeaponSpecs.OPTIC_EOTECH_GLB, float(spec["optic_scale"]), spec["sight"] as Vector3, 0.0)
	if optic == null:
		return null
	var riser := optic.find_child("CarbineRiser", true, false) as Node3D
	if riser != null:
		riser.visible = bool(spec["eotech_riser"])
	var details := MeshInstance3D.new()
	details.mesh = Foundry.optic_fittings()
	details.material_override = Foundry.optic_material()
	optic.add_child(details)
	var holo_mat := _mats.create_holo_mat(spec)
	apply_material_map(optic, {
		"hardware_pbr": _mats.hardware_mat,
		"eotech_glass": holo_mat,
	})
	return holo_mat


func _mount_ghost_sight(parent: Node3D, spec: Dictionary) -> void:
	var ghost := _mount_glb(parent, WeaponSpecs.OPTIC_GHOST_GLB, float(spec["optic_scale"]), spec["sight"] as Vector3, 0.0)
	if ghost == null:
		return
	apply_material_map(ghost, {
		"hardware_pbr": _mats.hardware_mat,
		"tritium_glow": _mats.tritium_mat,
	})


func _mount_peq15(parent: Node3D, spec: Dictionary) -> MeshInstance3D:
	var peq := _mount_glb(parent, WeaponSpecs.PEQ15_GLB, float(spec["peq_scale"]), spec["peq_pos"] as Vector3, 0.0)
	if peq == null:
		return null
	var accent: Color = spec["peq_color"]
	apply_material_map(peq, {
		"hardware_pbr": _mats.hardware_mat,
		"peq_led": _mats.create_peq_led_mat(accent),
	})

	var beam_len := 0.90
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.00050
	cyl.bottom_radius = 0.00135
	cyl.height = beam_len
	cyl.radial_segments = 8
	cyl.rings = 1

	var beam := MeshInstance3D.new()
	beam.name = "PeqLaserBeam"
	beam.mesh = cyl
	beam.material_override = _mats.create_laser_beam_mat(accent)
	beam.position = Vector3(0.022, 0.0075, -0.054 - beam_len * 0.5)
	beam.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peq.add_child(beam)
	return beam


func _mount_tactical_hands(gun: Node3D, spec: Dictionary) -> Dictionary:
	var front_grip: Vector3 = spec["front_grip"]
	var hand_pivot := Node3D.new()
	hand_pivot.name = "SupportHandPivot"
	hand_pivot.position = front_grip
	gun.add_child(hand_pivot)

	var left_hand := _mount_glb(
		hand_pivot,
		WeaponSpecs.LEFT_HAND_GLB,
		float(spec["left_hand_scale"]),
		spec["left_hand_offset"] as Vector3,
		0.0
	)
	if left_hand != null:
		apply_material_map(left_hand, {
			"hands_pbr": _mats.hands_mat,
			"watch_dial": _mats.watch_dial_mat,
		})

	var pump_node: Node3D = null

	var right_hand := _mount_glb(
		gun,
		WeaponSpecs.RIGHT_HAND_GLB,
		float(spec["right_hand_scale"]),
		spec["rear_grip"] as Vector3,
		0.0
	)
	if right_hand != null:
		apply_material_map(right_hand, {"hands_pbr": _mats.hands_mat})

	return {"forehand": hand_pivot, "rearhand": right_hand, "pump": pump_node}


static func apply_fittings(extra: MeshInstance3D, gun_id: String, skin_id: String) -> void:
	extra.mesh = Foundry.fittings(WeaponSpecs.GUN_SPECS[gun_id],gun_id,skin_id)
	extra.material_override = Foundry.material_for_skin(gun_id,skin_id)
	# Details on an imported moving part inherit its pivot and travel.
	var groups: Dictionary = extra.mesh.get_meta(&"moving_parts", {})
	for id in groups:
		var mount := extra.get_parent().find_child(id, true, false) as Node3D
		if mount:
			_mount_part(mount, &"Details", groups[id], extra.material_override)

# First-person fallback for static skins without their own animated round.
static func mount_loading_shell(model: Node3D, factory: MeshInstance3D) -> void:
	if model.has_node("LoadingShell") or not model.transform.is_equal_approx(Transform3D.IDENTITY):
		return
	var actions: Dictionary = factory.mesh.get_meta(&"moving_parts", {})
	if actions.has(&"LoadingShell"):
		_mount_part(model, &"LoadingShell", actions[&"LoadingShell"], factory.material_override)

static func apply_moving_parts(body: MeshInstance3D) -> void:
	var groups: Dictionary = body.mesh.get_meta(&"moving_parts", {})
	for child in body.get_children():
		if child.has_meta(&"weapon_action") and not groups.has(child.name):
			child.free()
	for id in groups:
		_mount_part(body, id, groups[id], body.material_override)

static func _mount_part(parent: Node3D, id: StringName, mesh: ArrayMesh, mat: Material) -> void:
	var child := parent.get_node_or_null(NodePath(id)) as MeshInstance3D
	if not child:
		child = MeshInstance3D.new()
		child.name = id
		parent.add_child(child)
		child.set_meta(&"weapon_action", true)
		set_layer_recursive(child, 2)
	child.transform = Transform3D.IDENTITY
	child.visible = id != &"LoadingShell"
	child.mesh = mesh
	child.material_override = mat

static func apply_material_map(node: Node, mat_by_name: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var src := mi.mesh.surface_get_material(i)
				if src == null:
					src = mi.get_active_material(i)
				var mname: String = src.resource_name if src != null else ""
				var sname: String = (mi.mesh as ArrayMesh).surface_get_name(i) if mi.mesh is ArrayMesh else ""
				if mat_by_name.has(mname):
					mi.set_surface_override_material(i, mat_by_name[mname] as Material)
				elif mat_by_name.has(sname):
					mi.set_surface_override_material(i, mat_by_name[sname] as Material)
				elif mi.name == "ReticleGlass" and mat_by_name.has("eotech_glass"):
					mi.set_surface_override_material(i, mat_by_name["eotech_glass"] as Material)
				elif mat_by_name.size() == 1:
					mi.set_surface_override_material(i, mat_by_name.values()[0] as Material)
	for child: Node in node.get_children():
		apply_material_map(child, mat_by_name)


static func apply_uniform_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var src := mi.mesh.surface_get_material(i)
				var mname: String = src.resource_name if src != null else ""
				if mname == "eotech_glass" or mi.name == "ReticleGlass":
					continue
				mi.set_surface_override_material(i, mat)
	for child: Node in node.get_children():
		apply_uniform_material(child, mat)


func _add_viewmodel_lights(rig: Node3D) -> void:
	# Clean studio top-left cool fill light (Layer 2 only) so chamfers & off-white panels pop
	var fill := OmniLight3D.new()
	fill.name = "ViewmodelCoolFill"
	fill.light_cull_mask = 2
	fill.light_color = Color(0.88, 0.93, 1.0)
	fill.light_energy = 1.18
	fill.omni_range = 2.4
	fill.position = Vector3(-0.34, 0.34, -0.18)
	rig.add_child(fill)

	# Crisp specular key light catching CNC bevels, chrome bolts & katana blade polish
	var rim := OmniLight3D.new()
	rim.name = "ViewmodelSpecKey"
	rim.light_cull_mask = 2
	rim.light_color = Color(1.0, 0.96, 0.90)
	rim.light_energy = 0.50
	rim.omni_range = 2.0
	rim.position = Vector3(0.32, 0.20, -0.50)
	rig.add_child(rim)


static func set_layer_recursive(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		set_layer_recursive(child, layer_mask)
