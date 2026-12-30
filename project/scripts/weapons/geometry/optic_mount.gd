extends "res://scripts/weapons/geometry/weapon_components.gd"

const Precision = preload("res://scripts/weapons/geometry/precision_fittings.gd")

# The same rail bridge fits the world and view meshes. Only the first-person
# reflex sight needs a separately rendered glass and reticle.
func generate(spec: Dictionary, scoped: bool) -> void:
	var sight: Vector3 = spec.sight
	if scoped:
		Precision.new(self).scope(sight.y*1000.0, GOLD)
		# Step from the factory rail to the scope's one-piece ring mount.
		_prism(Vector3(0,sight.y-0.054,-0.010),Vector3(0.024,0.020,0.195),BLACK)
		_rail(sight.y-0.050,-0.114,0.092)
		for z: float in [-0.077,0.044]:
			_clamp(sight.y-0.055,z)
	else:
		var bottom: float = sight.y-(0.070 if spec.eotech_riser else 0.056)*spec.optic_scale
		_prism(Vector3(0,bottom-0.003,sight.z-0.006),Vector3(0.028,0.010,0.084),ANODIZED)
		for z: float in [-0.035,0.021]:
			_clamp(bottom-0.004,sight.z+z)
		if spec.peq_enabled:
			# Side accessory on the fore-end, clear of the charging slot.
			_prism(spec.peq_pos-Vector3(0.005,0.003,0),Vector3(0.016,0.019,0.064),BLACK)

func _clamp(y: float,z: float) -> void:
	_prism(Vector3(0,y,z),Vector3(0.036,0.012,0.016),IRON)
	_cyl(Vector3(-0.020,y,z),Vector3(0.020,y,z),0.0046,0.0046,BLACK,16)
	_cyl(Vector3(-0.021,y,z),Vector3(0.021,y,z),0.0026,0.0026,EDGE,6)
