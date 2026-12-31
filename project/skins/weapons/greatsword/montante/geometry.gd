extends "res://scripts/weapons/geometry/melee_forge.gd"

func generate() -> void:
	# A long, leather-bound hilt with a steel scent-stopper pommel.
	band(-78.,318.,16.,HIDE)
	spiral(-234.,78.,16.,34,HIDE)
	for z: float in [-228.,-83.,69.]:
		band(z,12.,17.7,OXIDE)
		for d: float in [-5.,5.]: band(z+d,1.8,18.1,BLUED)
		band(z,2.2,18.,TARNISH)
	turned([Vector4(-311,8,9,0),Vector4(-308,11,12,0),Vector4(-302,19,21,0),
			Vector4(-291,24,26,0),Vector4(-279,24,26,0),Vector4(-242,16,17,0),
			Vector4(-235,17,18,0)],BLUED,.67)
	band(-285.,3.,26.,SATIN)
	band(-312.,5.,8.,SATIN,6.)
	band(79.,9.,22.,BLUED)
	# Swept steel quillons, loop guards and a pair of short parrying hooks.
	_shell(Vector3(0,0,-.095),Vector3(.049,.084,.036),BLUED)
	pin(95.,0.,24.6,6.8,SATIN)
	for s: float in [-1.,1.]:
		var arm := []
		for i in 19:
			var t := i/18.
			var r := 12.-5.8*sin(t*PI*.88)
			arm.append(Vector4(24.+t*176.,r,r*1.24,-92.-43.*t*t)*.001)
		_loft(Vector3.ZERO,arm,BLUED,Vector3(0,0,PI if s<0 else 0.),16,.62)
		_shell(Vector3(0,s*.196,-.134),Vector3(.024,.026,.027),SATIN,Vector3(-s*.42,0,0),.67)
		var loop := PackedVector3Array()
		for i in 41:
			var a := PI*i/40.
			loop.append(Vector3(s*(8.+58.*sin(a)),76.*cos(a),-99.-18.*sin(a)))
		cord_path(loop,5.4,BLUED,12)
		inlay([Vector2(312,18*s),Vector2(282,66*s),Vector2(315,46*s),Vector2(342,19*s)],2.,6.,SATIN,BLUED,.79)
	_prism(Vector3(0,0,-.211),Vector3(.014,.044,.218),BLUED)
	# The unsharpened ricasso provides an additional binding ahead of the guard.
	turned([Vector4(122,9,24,0),Vector4(299,9,24,0)],HIDE,.54)
	for j in 17:
		var z := 127.+j*10.
		turned([Vector4(z-4.5,9,24,0),Vector4(z,9.7,24.65,0),Vector4(z+4.5,9,24,0)],HIDE,.57)
	for z: float in [119.,302.]:
		turned([Vector4(z-4,10,25,0),Vector4(z+4,10,25,0)],BLUED,.55)
	var sections: Array[Vector4] = [
		Vector4(306,0,22,7),Vector4(338,0,34,6.5),Vector4(395,0,32,6.3),
		Vector4(890,0,26,4.8),Vector4(1140,0,22,3.9),Vector4(1270,0,16,3.3),
		Vector4(1352,0,7,2.1),Vector4(1390,0,0,0)]
	bevel(sections,[Vector2(-1,0),Vector2(-.92,.23),Vector2(-.59,.78),Vector2(-.26,1),
			Vector2(-.21,.92),Vector2(-.14,.68),Vector2(0,.61),Vector2(.14,.68),
			Vector2(.21,.92),Vector2(.26,1),Vector2(.59,.78),Vector2(.92,.23),Vector2(1,0)],
			[POLISH,SATIN,SATIN,POLISH,BLUED,SATIN,SATIN,BLUED,POLISH,SATIN,SATIN,POLISH])
