extends RefCounted

# Strike coordinates are relative to the shoulders, -Z forward. The two
# cameras share a contact phase, with separate framing for the viewmodel.
const STRIKES := ["MELEE_1","MELEE_2","MELEE_3","MELEE_AIR","MELEE_AIR_2"]

static func stance(style: String, pump: float, breath: float, preview: bool) -> Transform3D:
	var grip := Vector3(.11,-.21,-.415)
	var angles := Vector3(.51,-.65,-.52)
	match style:
		"cleave":
			grip = Vector3(.12,-.24,-.445)
			angles = Vector3(.81,-.6,-.35)
		"thrust":
			grip = Vector3(.22,-.27,-.16)
			angles = Vector3(.19,.66,.45)
		"lash":
			grip = Vector3(.31,-.23,-.285)
			angles = Vector3(.27,-.32,-.15)
	if preview:
		angles.y *= 1.29
		angles.x *= .65
	grip.y += .011*breath
	grip.z += .03*pump
	return Transform3D(Basis.from_euler(angles),grip)

static func stroke(spec: Dictionary, kind: String, t: float, first := false) -> Transform3D:
	var contact := float(spec.hit_phase)
	var swing := smoothstep(contact-.215,contact+.215,t)
	var arc := sin(PI*swing)
	var side := -1. if kind in ["MELEE_2","MELEE_AIR_2"] else 1.
	var end := kind == "MELEE_3"
	var across := side*(1.-2.*swing)
	var grip := Vector3(.09+.22*across,-.15+.18*across,-.355-.16*arc)
	var angle := Vector3(.48*across,-1.07*across,-1.08*side)
	match spec.anim_style:
		"draw_cut":
			grip.y = -.16 + (.06 if end else .16)*across
			angle.x = .49*across if not end else .08
			angle.z = -1.39*side
		"cleave":
			grip = Vector3(.08+.18*across,-.09+.14*across,-.39-.13*arc)
			angle = Vector3(.53*across+.11,-.91*across,-.88*side)
			if end:
				grip = Vector3(.06,.29-.55*swing,-.31-.23*arc)
				angle = Vector3(1.04-1.68*swing,-.09,.12)
		"thrust":
			var drive := smoothstep(.08,contact,t)*(1.-smoothstep(.42,.81,t))
			grip = Vector3(.285-.163*drive,-.215+.12*drive,-.09-(.255 if end else .205)*drive)
			angle = Vector3((.15*side)*(1.-drive),.66-.49*drive,.28*side)
			if first:
				grip = Vector3(.27-.135*drive,-.248+.031*drive,-.31-(.106 if end else .082)*drive)
				angle = Vector3(.315-.16*drive+.01*side,.29-.19*drive,.35)
		"lash":
			grip = Vector3(.14+.30*across,-.12+.065*across,-.28-.29*arc)
			angle = Vector3(.19*across,-1.25*across,-1.12*side)
			if end:
				angle = Vector3(1.05*across,.03,-.21)
	if first and spec.anim_style != "thrust":
		grip.y = grip.y*.58-.133
		grip.z -= .035
		angle.z *= .47
		angle.x += .12 * arc
	return Transform3D(Basis.from_euler(angle),grip)

static func strength(t: float) -> float:
	return smoothstep(0.,.14,t)*(1.-smoothstep(.71,1.,t))

static func view_hands(arms, frame: Transform3D, spec: Dictionary) -> void:
	var curl := Basis(Vector3.RIGHT,-1.13)
	var right := frame * Transform3D(curl,curl*Vector3(.033,0,.07))
	var left := Transform3D(Basis.from_euler(Vector3(.35,-.3,.3)), Vector3(-.32,-.38,-.34))
	var shared := spec.has("support_z")
	if shared:
		var z := float(spec.support_z)*float(spec.vm_scale)
		var axis := Basis(Vector3.BACK,1.16 if z<0. else -.48)*curl
		left = frame * Transform3D(axis,Vector3(0,0,z)+axis*Vector3(-.032,0,.07))
	arms.pose(left,right,1.,0. if shared else .42,Vector2(0,.37))
