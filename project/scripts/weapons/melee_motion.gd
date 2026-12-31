extends RefCounted

# Strike coordinates are relative to the shoulders, -Z forward. The two
# cameras share a contact phase, with separate framing for the viewmodel.
const STRIKES := ["MELEE_1","MELEE_2","MELEE_3","MELEE_AIR","MELEE_AIR_2"]

var _last_phase := -1.
var _handoff := Transform3D.IDENTITY
var _age := 1.

func reset_view() -> void:
	_last_phase = -1.
	_age = 1.

func view_spin(spec: Dictionary, idle: Transform3D, t: float, contact: float) -> Transform3D:
	var draw := smoothstep(0.,contact*.56,t)
	var cut := smoothstep(contact*.46,contact*1.54,t)
	var arc := sin(PI*cut)
	var across := 1.-2.*cut
	var long_pole: bool = spec.anim_style == "thrust"
	var x := .16+.235*across
	var y := -.244+.063*arc-.035*cut
	var z := -.397-.107*arc
	var rot := Vector3(.19-.12*cut,-1.04*across,-1.15+.34*cut)
	if long_pole:
		x = .24+.118*across
		z = -.305-.076*arc
		rot = Vector3(.14,.19-.66*across,.27)
	var target := Transform3D(Basis.from_euler(rot),Vector3(x,y,z))
	return idle.interpolate_with(target,draw*(1.-smoothstep(contact*1.54,.985,t)))

# Bridge rapid re-taps and early cancels from the last rendered hand pose.
func view_handoff(last: Transform3D, next: Transform3D, phase: float, dt: float) -> Transform3D:
	if _last_phase >= 0. and phase < _last_phase:
		_handoff = last
		_age = 0.
	_last_phase = phase
	_age = minf(1.,_age+dt)
	if _age >= .059: return next
	return _handoff.interpolate_with(next,smoothstep(0.,.059,_age))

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

# The blade stays close while loading, then travels around the outside of
# the knee. Keep the long shaft between the two hands throughout the sweep.
static func spin_grip(style: String, wind: float, extend: float, finish: float) -> Transform3D:
	var hand := Vector3(.32,-.21,-.26)
	var rot := Vector3(.15,-1.08,-1.33)
	var travel := Vector3(.16,.045,-.10)
	match style:
		"draw_cut", "cleave":
			hand = Vector3(.19,-.19,-.32)
			travel = Vector3(.115,.04,-.136)
			rot.y = -.86 if style == "draw_cut" else -.69
		"thrust":
			hand = Vector3(.29,-.225,-.115)
			travel = Vector3(-.135,.087,-.081)
			rot = Vector3(.16,.66,.46)
		"lash":
			rot = Vector3(.18,-1.21,-1.08)
			travel = Vector3(.18,.07,-.085)
	hand += travel*extend + Vector3(-.165,.01,-.018)*finish
	hand += Vector3(.02,-.045,.055)*wind
	rot.y += -.13*wind + (.38 if style=="thrust" else .68)*finish
	rot.x += .12*wind-.09*finish
	rot.z += .17*finish
	return Transform3D(Basis.from_euler(rot),hand)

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
