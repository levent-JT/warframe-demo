extends "res://scripts/weapons/weapon_mesh_builder.gd"

# Each player has their own node. Only geometry and immutable paint are shared.
static var _meshes := {}
static var _coatings := {}

static func finish(tint: Color) -> StandardMaterial3D:
	if not _coatings.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.metallic = 0.64
		mat.roughness = 0.35
		_coatings[tint] = mat
	return _coatings[tint]

static func band_mesh(style: String, twin: bool) -> ArrayMesh:
	var key := style + ("_twin" if twin else "")
	if not _meshes.has(key):
		var builder = new()
		builder.generate(style, twin)
		_meshes[key] = builder.commit_mesh()
	return _meshes[key]

func generate(style: String, twin: bool) -> void:
	for i in (2 if twin else 1):
		if style == "scope" or style == "short_scope":
			# Short scopes have a rear bell only. Never span the glass.
			var short_bell := style == "short_scope"
			var z := 0.068 - (0.008 if short_bell else 0.14)*i
			var inner := 0.024 if short_bell else 0.020
			var outer := 0.0318 if short_bell else 0.024
			var centre := Vector3.BACK*z
			var edge := Vector3.BACK*0.002
			_cyl(centre-edge*1.45, centre-edge, inner, outer, EDGE, 40, false, false)
			_cyl(centre-edge, centre+edge, outer, outer, EDGE, 40, false, false)
			_cyl(centre+edge, centre+edge*1.45, outer, inner, EDGE, 40, false, false)
		elif style == "compact":
			var z := 0.014 - i*0.031
			for sign_x in [-1,1]:
				_prism(Vector3(sign_x*0.018,-0.033,z),Vector3(0.006,0.034,0.003),EDGE)
			_prism(Vector3(0,-0.016,z),Vector3(0.042,0.003,0.003),EDGE)
		else:
			for sign_x in [-1,1]:
				_prism(Vector3(sign_x*0.029,0,0.012-i*0.024),Vector3(0.003,0.026,0.004),EDGE)
