extends RefCounted

var _hinges: Array[Vector3] = [Vector3.RIGHT,Vector3.RIGHT,Vector3.RIGHT,Vector3.RIGHT]

func reset() -> void:
	_hinges.fill(Vector3.RIGHT)

# Transport the hinge plane from frame to frame. A shortest-arc quaternion
# from DOWN to the segment would flip at the opposite pole during a vault.
func solve(_bones: Array[Transform3D],index: int,anchor: Vector3,target: Vector3,pole: Vector3,a: float,b: float,dt: float) -> void:
	var dir := anchor.direction_to(target)
	if dir.is_zero_approx():
		dir = Vector3.DOWN
	var reach := anchor.distance_to(target)
	var limit := a+b-0.001
	var soften := 0.048
	if reach>limit-soften:
		reach = limit-soften*exp((limit-soften-reach)/soften)
	var dist := maxf(reach,absf(a-b)+0.025)
	var along := (dist*dist+a*a-b*b)/(2.0*dist)
	var hinge := (index-3)/3
	var sign_hinge := 1.0 if hinge%2==0 else -1.0
	var frame := _bones[0].basis
	var old := frame*_hinges[hinge]
	var axis := old.slide(dir).normalized()
	var desired := dir.cross(pole.normalized())*sign_hinge
	if axis.is_zero_approx():
		axis = frame.x.slide(dir).normalized()
		if axis.is_zero_approx():
			axis = frame.z.slide(dir).normalized()
	if not desired.is_zero_approx():
		var delta := axis.signed_angle_to(desired.normalized(),dir)
		var w := (1.0-exp(-40.0*dt))*smoothstep(0.09,0.40,desired.length())
		axis = axis.rotated(dir,clampf(delta*w,-13*dt,13*dt))
	_hinges[hinge] = frame.inverse()*axis
	var bend := axis.cross(dir)*sign_hinge
	var joint := anchor+dir*along+bend*sqrt(maxf(0,a*a-along*along))
	var tip := anchor+dir*dist
	var up := joint.direction_to(anchor)
	var lower := tip.direction_to(joint)
	_bones[index] = Transform3D(Basis(axis,up,axis.cross(up)).orthonormalized(),anchor)
	_bones[index+1] = Transform3D(Basis(axis,lower,axis.cross(lower)).orthonormalized(),joint)
	_bones[index+2].origin = tip

# Reuse the damped joint's bend plane. Hands and feet need opposite signs.
func contact(_current: Array[Transform3D],i: int,parent: Transform3D,base: Transform3D,tip: Basis,
		target: Vector3,a: float,b: float,bend: float) -> void:
	if target.is_zero_approx(): return
	var reach := clampf(target.length(),absf(a-b)+.048,a+b-.002)
	var dir := target.normalized()
	var hinge := base.basis.x.slide(dir).normalized()
	if hinge.is_zero_approx():
		return
	var along := (a*a-b*b+reach*reach)/(2*reach)
	var joint := dir*along+hinge.cross(dir)*(bend*sqrt(maxf(0.0,a*a-along*along)))
	var up := -joint.normalized()
	var distal := (joint-dir*reach).normalized()
	var upper := Basis(hinge,up,hinge.cross(up))
	var lower := Basis(hinge,distal,hinge.cross(distal))
	_current[i].basis = parent.basis.inverse()*upper
	_current[i+1].basis = upper.inverse()*lower
	_current[i+2].basis = lower.inverse()*tip
