extends RefCounted

# Strike coordinates are relative to the shoulders, -Z forward. The two
# cameras share a contact phase, with separate framing for the viewmodel.
const STRIKES := ["MELEE_1","MELEE_2","MELEE_3","MELEE_AIR","MELEE_AIR_2"]

var _last_action := ""
var _last_phase := -1.
var _handoff := Transform3D.IDENTITY
var _age := 1.

func reset_view() -> void:
	_last_action = ""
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
	if spec.anim_style == "dagger":
		rot = Vector3(.23-.11*cut,.12-.74*across,.29-.48*cut)
		x = .18+.19*across
	if long_pole:
		x = .24+.118*across
		z = -.305-.076*arc
		rot = Vector3(.14,.19-.66*across,.27)
	var target := Transform3D(Basis.from_euler(rot),Vector3(x,y,z))
	return idle.interpolate_with(target,draw*(1.-smoothstep(contact*1.54,.985,t)))

# Bridge rapid re-taps and early cancels from the last rendered hand pose.
func view_handoff(last: Transform3D, next: Transform3D, phase: float, dt: float, action := "") -> Transform3D:
	if _last_phase >= 0. and (action != _last_action or phase < _last_phase):
		_handoff = last
		_age = 0.
	_last_action = action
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

# Anchor the fastest part of each arc to the combat clock. A short blade
# accelerates sooner, the heavy blade keeps its momentum past contact.
static func swing_phase(contact: float, t: float) -> float:
	var span := minf(.285,contact*.83)
	return smoothstep(contact-span,contact+span,t)

static func strength(t: float, contact: float) -> float:
	return smoothstep(0.,contact*.74,t)*(1.-smoothstep(maxf(.57,contact+.21),1.,t))

static func stroke(spec: Dictionary, kind: String, t: float, first := false) -> Transform3D:
	var contact := float(spec.get("hit_phase",.22))
	var swing := swing_phase(contact,t)
	var arc := sin(PI*swing)
	var side := -1. if kind in ["MELEE_2","MELEE_AIR_2"] else 1.
	var end := kind == "MELEE_3"
	var air := kind in ["MELEE_AIR","MELEE_AIR_2"]
	var across := side*(1.-2.*swing)
	var grip := Vector3(.09+.22*across,-.15+.15*across,-.355-.16*arc)
	var angle := Vector3(.48*across,-1.07*across,-1.08)
	match spec.anim_style:
		"draw_cut":
			grip.y = -.16 + (.045 if end else .15)*across
			angle.x = .43*across if not end else .08
			angle.z = -1.18+.32*swing if side>0. else -.86+1.46*swing
		"cleave":
			grip = Vector3(.08+.18*across,-.09+.14*across,-.39-.13*arc)
			angle = Vector3(.47*across+.11,-.91*across,-.86+.49*swing)
			if end:
				grip = Vector3(.06,.29-.55*swing,-.31-.23*arc)
				angle = Vector3(1.04-1.68*swing,-.09,.12)
		"thrust":
			var drive := smoothstep(.04,contact,t)*(1.-smoothstep(contact+.07,.86,t))
			var low := side<0.
			var rise := -.14 if low else .045
			grip = Vector3(.27-.158*drive,-.186+rise+.082*drive,-.084-(.177 if end else .134)*drive)
			angle = Vector3(lerpf(.31*side,.12 if low else -.07,drive),.54-.36*drive,.34)
			if end:
				grip.y += .08*(1.-drive)
				angle.x -= .12*(1.-drive)
			if first:
				grip = Vector3(.29-.162*drive,-.253+.05*drive+.35*rise,-.31-(.174 if end else .115)*drive)
				angle = Vector3(.32-.18*drive-.09*side,.36-.23*drive,.35)
		"lash":
			grip = Vector3(.14+.30*across,-.12+.065*across,-.28-.29*arc)
			angle = Vector3(.19*across,-1.25*across,-1.02+.38*swing)
			if end:
				angle = Vector3(.88*across+.12,.03,-.21)
		"dagger":
			grip = Vector3(.095+.31*across,-.045+.18*across,-.30-.275*arc)
			angle = Vector3(.42*across,-1.16*across,-.86+.32*swing)
			if end:
				var drive := smoothstep(.02,contact+.045,t)*(1.-smoothstep(.37,.82,t))
				grip = Vector3(.29,-.19,-.11).lerp(Vector3(.075,-.095,-.64),drive)
				angle = Vector3(.11,-.12,-.14)
	if air:
		grip.y += .077*across+.05*side*arc
		grip.z -= .018*arc
		angle.x += .19*across-.105*side*arc
	if first and spec.anim_style != "thrust":
		grip.y = grip.y*.58-.133
		grip.z -= .035
		angle.z *= .47
		angle.x += .18 * arc
		angle.y += .23*arc
		if spec.anim_style=="dagger":
			angle.y *= .72
			angle.z = .24-.44*swing
			grip.x = .14+.215*across if not end else grip.x
			grip.z = maxf(grip.z,-.56)
	return Transform3D(Basis.from_euler(angle),grip)

# Wall attacks lead with the point. Draw the hands back before the end
# of the flight, even if the player keeps the blade equipped afterwards.
static func wall(spec: Dictionary, t: float, pitch: float, first := false) -> Transform3D:
	var contact := float(spec.get("hit_phase",.22))
	var drive := smoothstep(.02,contact,t)*(1.-smoothstep(contact+.08,.89,t))
	var pole: bool = spec.anim_style == "thrust"
	var grip := Vector3(.25,-.19,-.28).lerp(Vector3(.098,-.08,-.535),drive)
	var rot := Vector3(.32+pitch*.5-.28*drive,-.48+.44*drive,-.42)
	if pole:
		grip = Vector3(.265,-.24,-.09).lerp(Vector3(.11,-.11,-.22),drive)
		rot = Vector3(.16+pitch*.5-.16*drive,.54-.37*drive,.34)
	if first:
		grip = Vector3(.25,-.23,-.33).lerp(Vector3(.084,-.17,-.57),drive)
		rot.x = .35-.19*drive
	return Transform3D(Basis.from_euler(rot),grip)

# The blade stays close while loading, then travels around the outside of
# the knee. Keep the long shaft between the two hands throughout the sweep.
static func spin_grip(style: String, wind: float, extend: float, finish: float) -> Transform3D:
	var hand := Vector3(.32,-.21,-.26)
	var rot := Vector3(.15,-1.08,-1.33)
	var travel := Vector3(.218,.125,-.205)
	match style:
		"draw_cut", "cleave":
			hand = Vector3(.19,-.19,-.32)
			travel = Vector3(.067,.112,-.247) if style=="draw_cut" else Vector3(.042,.136,-.267)
			rot.y = -.86 if style == "draw_cut" else -.69
		"thrust":
			hand = Vector3(.32,-.225,-.18)
			travel = Vector3(-.035,.148,-.171)
			rot = Vector3(.16,.87,.46)
		"lash":
			rot = Vector3(.18,-1.21,-1.08)
			travel = Vector3(.235,.11,-.155)
	var across := Vector3(-.205,.051,-.046)
	if style=="thrust": across = Vector3(-.113,.066,-.021)
	hand += travel*extend + across*finish
	hand += Vector3(.034,-.028,.076)*wind
	rot.y += -.19*wind + (.38 if style=="thrust" else .89)*finish
	rot.x += .12*wind-.09*finish
	rot.z += .17*finish
	return Transform3D(Basis.from_euler(rot),hand)

static func view_hands(arms, frame: Transform3D, spec: Dictionary) -> void:
	var curl := Basis(Vector3.RIGHT,-1.13)
	var offset: Vector3 = spec.get("vm_offset",Vector3.ZERO)
	var right := frame * Transform3D(curl,offset+curl*Vector3(.033,0,.07))
	var left := Transform3D(Basis.from_euler(Vector3(.35,-.3,.3)), Vector3(-.32,-.38,-.34))
	var shared := spec.has("support_z")
	if shared:
		var z := float(spec.support_z)*float(spec.vm_scale)
		var axis := Basis(Vector3.BACK,1.16 if z<0. else -.48)*curl
		left = frame * Transform3D(axis,offset+Vector3(0,0,z)+axis*Vector3(-.032,0,.07))
	arms.pose(left,right,1.,0. if shared else .42,Vector2(0,.37))
