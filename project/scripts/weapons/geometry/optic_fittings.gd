extends "res://scripts/weapons/weapon_mesh_builder.gd"

# Fixed to the housing, never to the parallax glass. Coordinates in mm.
func generate() -> void:
	for side: int in [-1,1]:
		_box(28*side,-3,0,1.6,29,39,ANODIZED)
		_box(28.9*side,3,0,0.8,7,28,SUIT)
		for j in 4:
			_box(29.4*side,3,j*5-8,0.5,4,2,IRON)
		for z: int in [-14,14]:
			_cyl(Vector3(.029*side,-.015,z*.001),Vector3(.031*side,-.015,z*.001),.003,.003,IRON,16)
			_cyl(Vector3(.0308*side,-.015,z*.001),Vector3(.0315*side,-.015,z*.001),.0017,.0017,SEAL,6)
		_box(25.1*side,0,26,1.5,38,1.2,IRON)
		_box(23*side,-42,-3,5,3,55,IRON)
	# Rear control keys are the most visible detail below the aperture in ADS.
	_box(0,-31,40,41,14,3,BLACK)
	for j: int in [-1,0,1]:
		var x := j*.011
		_cyl(Vector3(x,-.031,.041),Vector3(x,-.031,.043),.0049,.0049,IRON,20)
		_cyl(Vector3(x,-.031,.0425),Vector3(x,-.031,.0437),.004,.004,SEAL,20)
		_box(j*11,-31,43.8,5,.9,.5,PLATE)
		if j>0:
			_box(j*11,-31,43.8,.9,5,.5,PLATE)
		elif j==0:
			_box(0,-29,43.8,5,.7,.5,PLATE)
			_box(0,-33,43.8,5,.7,.5,PLATE)
	_box(0,-23,28,37,2,4,ANODIZED)
	_box(0,-22.3,29.9,6,.9,.6,EDGE)
	# Stepped battery cover, knurled rim and slotted adjuster.
	var p := Vector3(-.025,-.033,-.008)
	_cyl(p,p+Vector3.LEFT*.004,.010,.010,BLACK,28)
	_cyl(p+Vector3.LEFT*.004,p+Vector3.LEFT*.007,.0085,.008,IRON,28)
	_cyl(p+Vector3.LEFT*.007,p+Vector3.LEFT*.0076,.006,.006,ANODIZED,24)
	_box(-32.7,-33,-8,.6,2,9,SEAL)
	for i in 20:
		var a := TAU*i/20.0
		_prism(p+Vector3(-.005,.0084*cos(a),.0084*sin(a)),Vector3(.003,.001,.0012),BLACK,Vector3(a,0,0))

func _box(x: float,y: float,z: float,w: float,h: float,d: float,col: Color) -> void:
	_prism(Vector3(x,y,z)*.001,Vector3(w,h,d)*.001,col)
