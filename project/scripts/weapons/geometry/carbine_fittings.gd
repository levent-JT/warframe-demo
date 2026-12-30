extends "res://scripts/weapons/weapon_mesh_builder.gd"

# Coordinates in millimetres in the adapted carbine frame. Keep the mag floor
# and the charging handle clear for the viewmodel's existing travel.
func generate() -> void:
	_rear_sight()
	_cheek_pad()
	_charging_handle(moving(&"ChargingHandle"))
	# Riser foot, cross bolts and clamp jaws span the 115–122 mm gap.
	_block(0,119,-18,34,9,65,ANODIZED)
	_block(0,122,-18,40,2.4,68,IRON)
	for s: int in [-1,1]:
		_block(14*s,114,-18,6,9,63,BLACK)
		for z: int in [-39,4]:
			_socket(s,16,115,z,4)
		# Fence and cross pins on the lower, with a flared magazine collar.
		_block(15.4*s,-4,13,4,7,83,ANODIZED)
		_block(15.8*s,52,12,3,4,78,IRON)
		_block(15.5*s,24,45,3.8,51,5,ANODIZED)
		_block(15.5*s,24,-20,3.8,51,5,ANODIZED)
		for z: int in [-16,47,138]:
			_socket(s,15,49,z,4)
		_socket(s,14,34,86,2.9)
		# Handguard collars and low-profile captive screws.
		_block(24*s,86,-41,5,35,16,ANODIZED)
		_block(24*s,86,-279,5,31,11,ANODIZED)
		for z: int in [-41,-279]:
			for y: int in [78,94]:
				_socket(s,26,y,z,3.5)
		for j in 4:
			_block(21*s,74,-77-j*50,9,3,25,BLACK)
		# Stock guide and recoil pad seam.
		_block(19*s,85,280,5,16,98,SUIT)
		_block(21*s,86,278,2,3,76,ANODIZED)
		_socket(s,21,85,318,6)
		_socket(s,11,48,315,5)
		for j in 6:
			_block(14*s,91-j*12,343,11,4,9,BLACK)
	# Accessory adapter, finger stop shoe and captive fasteners.
	_block(26,87,-261,7,18,56,BLACK)
	_block(0,45,-184,21,6,31,SUIT)
	_block(0,42,-184,19,2,28,BLACK)
	for z: int in [-194,-174]:
		_cyl(Vector3(0,.0408,z*.001),Vector3(0,.043,z*.001),.0026,.0026,IRON,8)
	# Receiver release and left-side serial plate, clear of the ejection port.
	_block(-15,84,22,3,17,58,SUIT)
	_block(-16.5,84,22,1,14,55,ANODIZED)
	for j in 13:
		_block(-17.1,84,8+2*j,.4,5,1.1 if j%3 else .5,EDGE)
	_block(-17.1,80,20,.4,.6,25,IRON)
	for z: int in [1,43]:
		_socket(-1,17,84,z,2.1)
	_block(-16,62,58,4,24,7,IRON)
	_block(-19,70,58,5,12,14,BLACK)
	for j in 4:
		_block(-21.5,66+2.4*j,58,1.1,1,11,IRON)
	for j in 3:
		_block(-15.2,31,4+9*j,3,16,5,IRON,0.40)
	_block(-15.2,16,13,3,2,30,CRIMSON)
	_block(-14.4,54,112,2,3,6,CRIMSON)
	_block(-14,46,124,2,3,6,PLATE)
	# Rear nut and grip ridges on the stock tube.
	for z: int in [171,177,181,204,211]:
		_cyl(Vector3(0,.086,(z-2)*.001),Vector3(0,.086,(z+2)*.001),.016,.016,BLACK,28)

func _cheek_pad() -> void:
	# Follow the stock's rising comb while leaving both tan shoulders visible.
	_loft(Vector3.ZERO, [
		Vector4(.256,.006,.001,-.110), Vector4(.263,.009,.0025,-.113),
		Vector4(.273,.010,.003,-.116), Vector4(.282,.010,.003,-.117),
		Vector4(.305,.010,.003,-.117), Vector4(.325,.010,.003,-.116),
		Vector4(.333,.009,.0026,-.1155), Vector4(.337,.007,.001,-.115)],
		SUIT, Vector3(PI/2,0,0), 24, .62)
	for i in 9:
		var z := 275.0 + i*6.0
		var y := 120.0 - maxf(0.0,absf(z-294)-11)*.052
		_block(0,y,z,15,1.3,2.8,ANODIZED)
	for z: int in [268,331]:
		var y := 117.5 if z==268 else 118.4
		var at := Vector3(0,y,z)*.001
		_cyl(at-Vector3.UP*.002,at+Vector3.UP*.0005,.0024,.0024,IRON,18)
		_cyl(at,at+Vector3.UP*.0007,.0014,.0014,SEAL,6)

func _rear_sight() -> void:
	# Keep the GLB's aperture open. The low cheeks fold around the hinge
	# without rising into the red dot's optical path.
	_block(0,121,146,30,3.5,28,ANODIZED)
	_block(0,123,149,24,3,14,BLACK)
	for s: int in [-1,1]:
		_block(10.5*s,130,147,4,18,10,IRON)
		_block(10.5*s,138,147,4,5,9,ANODIZED)
		_socket(s,12,126,147,4)
		_socket(s,14,117,138,3.2)
		for i in 3:
			_block(s*(4+i*2.5),121.6,160,.95,1.8,1.6,EDGE if i==0 else IRON)
	var at := Vector3(0,134,151.3)*.001
	for i in 24:
		var a := TAU*i/24
		var offset := Vector3(0,4.6,0).rotated(Vector3.BACK,a)
		_prism(at+offset*.001,Vector3(1.4,2.6,2)*.001,BLACK,Vector3(0,0,a),.19)
	# Windage wheel with a notched outer face and recessed axis.
	for x in [13,15,17]:
		_cyl(Vector3(-x,126,147)*.001,Vector3(-x-1.5,126,147)*.001,.0055,.0055,BLACK,18)
	_socket(-1,18,126,147,3.6)
	# Keyways interrupt the otherwise continuous rear castle nut.
	for i in 12:
		var a := i*TAU/12
		var pos := Vector3(0,86,182)+Vector3(0,16,0).rotated(Vector3.BACK,a)
		_prism(pos*.001, Vector3(4,2,6)*.001,ANODIZED,Vector3(0,0,a),.3)

func _charging_handle(target: RefCounted) -> void:
	target._block(0,101,152,12,5,43,IRON)
	target._block(0,102,177,33,6,6,ANODIZED)
	for s: int in [-1,1]:
		target._block(22*s,101,175,15,9,11,BLACK)
		target._block(27*s,101,174,6,9,16,ANODIZED)
		for i in 5:
			target._block((17+i*2.6)*s,101,180.6,1.4,7,1.6,IRON)
		var pin := Vector3(20*s,105,174)*.001
		target._cyl(pin,pin+Vector3.UP*.0015,.0025,.0025,IRON,16)
		target._cyl(pin,pin+Vector3.UP*.0017,.0013,.0013,SEAL,6)
	target._block(-28,101,166,6,7,6,IRON)

func _block(x: float,y: float,z: float,w: float,h: float,d: float,col: Color,angle := 0.0) -> void:
	_prism(Vector3(x,y,z)*.001,Vector3(w,h,d)*.001,col,Vector3(angle,0,0),.26)

func _socket(s: int,x: float,y: float,z: float,r: float) -> void:
	var p := Vector3(s*x,y,z)*.001
	var d := Vector3.RIGHT*s*.001
	_cyl(p-d*3,p+d*1.3,r*.0011,r*.001,BLACK,16)
	_cyl(p+d,p+d*1.8,r*.0008,r*.0008,IRON,16)
	_cyl(p+d*1.7,p+d*2.1,r*.00045,r*.00045,SEAL,6)
