extends RefCounted

# One cycle per wall impulse. The climb takes two cycles to return to
# the same foot. All offsets live in the runner's local frame.
var phase := 0.
var drive := 0.
var flight := 0.
var sweep := 0.
var stride := 0.
var _travel := 1.
var _span := .30

func sample(time: float, period: float, side: float, velocity: Vector3, normal: Vector3) -> void:
	phase = clampf(time/maxf(period,.001),0.,1.)
	drive = smoothstep(.035,.43,phase)*(1.-smoothstep(.51,.97,phase))
	flight = smoothstep(.27,.63,phase)*(1.-smoothstep(.69,1.,phase))
	sweep = smoothstep(.02,.39,phase)*(1.-smoothstep(.49,.99,phase))
	stride = phase + (1. if side>0. else 0.)
	var along := velocity.dot(Vector3.UP.cross(normal).normalized())
	if absf(along)>.5: _travel = signf(along)
	_span = clampf(absf(along)*period*.105,.22,.39)

func along_wall(n: Vector3) -> Vector3:
	return Vector3.UP.cross(n).normalized()*_travel

func climb_phase(side: float) -> float:
	return fposmod(stride+(1. if side>0. else 0.),2.)

func lift(t: float) -> float:
	return smoothstep(.29,.92,t)*(1.-smoothstep(1.30,1.95,t))

func climb_ankle(t: float, side: float, tangent: Vector3) -> Vector3:
	# Extend the driving leg as the pelvis rises, trailing the ankle
	# before bringing the heel forward under the lifted knee.
	var press := smoothstep(.035,.47,t)
	var reset := smoothstep(.75,1.82,t)
	var height := -.35-.387*(press-reset)
	return tangent*side*(.146+.046*lift(t))+Vector3.UP*height

func dash_ankle(n: Vector3) -> Vector3:
	# Start ahead of the hip so the support shoe travels back along
	# the surface during the short, loaded portion of the hop.
	var height := -.315-.225*drive+.045*flight
	return along_wall(n)*(_span*(1.-2.*sweep))+Vector3.UP*height

func free_ankle(n: Vector3) -> Vector3:
	var knee := smoothstep(.04,.46,phase)*(1.-smoothstep(.55,1.,phase))
	return n*(.16+.08*knee)+Vector3.UP*(-.61+.32*knee)+along_wall(n)*(-.26+.54*knee)

# Guide the toes along the leg's recovery arc. A lightly rolled shoe
# can brush the wall without rotating the entire ankle onto the plane.
func climb_sole(n: Vector3, t: float, side: float) -> Basis:
	var push := smoothstep(.0,.56,t)*(1.-smoothstep(1.15,1.88,t))
	return Basis.looking_at(-n)*Basis.from_euler(Vector3(-.22-.83*push,-side*.23,side*.08))

func dash_sole(n: Vector3) -> Basis:
	var along := along_wall(n)
	var roll := along.cross(n).y
	return Basis.looking_at(along)*Basis.from_euler(Vector3(.12-.79*drive-.28*flight,0.,roll*.33))

# Slide the hand back during support, then clear the surface before
# reaching forward again. A side stride travels much faster than a climb.
func palm_slide(n: Vector3, dash: float, climb: float) -> Vector3:
	var latch := maxf(0.,1.-dash-climb)
	var slide := Vector3(.0,.115,-.21).slide(n)*latch
	if dash>0.:
		slide += (along_wall(n)*(.23-.435*sweep)+Vector3.UP*(.075-.18*drive))*dash
	if climb>0.:
		slide += (Vector3.UP*(.235-.37*sweep)+Vector3.LEFT*(.035+.06*flight)).slide(n)*climb
	return slide
