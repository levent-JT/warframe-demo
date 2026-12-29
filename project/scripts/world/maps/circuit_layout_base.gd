extends RefCounted

const BOTH := [-1.0,1.0]
var b: MeshBatcher
var p: ArenaPrefabs

func _init(batcher: MeshBatcher,prefabs: ArenaPrefabs) -> void:
	b = batcher
	p = prefabs

func build_layout() -> void:
	pass

# Reinforced corners, aluminum coping, recessed louver vents, top bands & floor curb (all extra trim collide = false).
func _block(x: float,z: float,w: float,d: float,h: float,mat := "white_panel") -> void:
	var at := Vector3(x,0,z)
	b.add_chamfered_box(at+Vector3.UP*h*0.5,Vector3(w,h,d),0.12,mat)
	# Floor perimeter curb highlight + recessed charcoal plinth
	b.add_box(at+Vector3.UP*0.025,Vector3(w+0.16,0.05,d+0.16),"trim_metal",false,false)
	b.add_box(at+Vector3.UP*0.15,Vector3(w+0.06,0.24,d+0.06),"dark_steel",false,false)
	# Crisp aluminum top chamfer coping collar + recessed channel framing brand accent & soffit light
	b.add_box(at+Vector3.UP*(h-0.032),Vector3(maxf(0.2,w-0.14),0.072,maxf(0.2,d-0.14)),"trim_metal",false,false)
	b.add_box(at+Vector3.UP*(h-0.155),Vector3(w+0.044,0.04,d+0.044),"dark_steel",false,false)
	b.add_box(at+Vector3.UP*(h-0.28),Vector3(w+0.038,0.21,d+0.038),"accent_red",false,false)
	b.add_box(at+Vector3.UP*(h-0.405),Vector3(w+0.046,0.045,d+0.046),"dark_steel",false,false)
	b.add_box(at+Vector3.UP*(h-0.46),Vector3(w+0.042,0.044,d+0.042),"soffit_light",false,false)

	var hx := w * 0.5
	var hz := d * 0.5
	# Recessed dark-titanium vertical corner guard ribs & aluminum clamp collars at all 4 corners
	if h >= 1.1:
		var rib_h := maxf(0.32, h - 0.72)
		var rib_y := 0.26 + rib_h * 0.5
		for sx: float in BOTH:
			for sz: float in BOTH:
				var cx := sx * (hx - 0.042)
				var cz := sz * (hz - 0.042)
				b.add_box(at + Vector3(cx, rib_y, cz), Vector3(0.145, rib_h, 0.145), "dark_steel", false, false)
				b.add_box(at + Vector3(cx, 0.34, cz), Vector3(0.17, 0.06, 0.17), "trim_metal", false, false)
				if rib_h >= 0.85:
					b.add_box(at + Vector3(cx, 0.26 + rib_h - 0.06, cz), Vector3(0.17, 0.06, 0.17), "trim_metal", false, false)

	# Subtle dark-steel recessed technical louver / maintenance vent inset on longer faces
	if mat != "wall_grip" and h >= 1.35:
		var vent_h := clampf(h * 0.28, 0.38, 0.84)
		var vent_y := clampf(h * 0.44, 0.58, minf(h - 0.74, 2.1))
		if w >= 2.8:
			var vent_w := clampf(w * 0.36, 0.92, 2.2)
			for sz: float in BOTH:
				b.add_box(at + Vector3(0.0, vent_y, sz * (hz + 0.012)), Vector3(vent_w + 0.12, vent_h + 0.10, 0.028), "steel", false, false)
				b.add_box(at + Vector3(0.0, vent_y, sz * (hz + 0.022)), Vector3(vent_w, vent_h, 0.022), "wall_grip", false, false)
				b.add_box(at + Vector3(0.0, vent_y + vent_h * 0.5 + 0.02, sz * (hz + 0.028)), Vector3(vent_w * 0.65, 0.032, 0.024), "trim_metal", false, false)
		if d >= 2.8:
			var vent_d := clampf(d * 0.36, 0.92, 2.2)
			for sx: float in BOTH:
				b.add_box(at + Vector3(sx * (hx + 0.012), vent_y, 0.0), Vector3(0.028, vent_h + 0.10, vent_d + 0.12), "steel", false, false)
				b.add_box(at + Vector3(sx * (hx + 0.022), vent_y, 0.0), Vector3(0.022, vent_h, vent_d), "wall_grip", false, false)
				b.add_box(at + Vector3(sx * (hx + 0.028), vent_y + vent_h * 0.5 + 0.02, 0.0), Vector3(0.024, 0.032, vent_d * 0.65), "trim_metal", false, false)

	if h>=3.0:
		for s: float in BOTH:
			for t: float in BOTH:
				b.add_box(at+Vector3((w*0.5-0.25)*s,h*0.47,d*0.5*t),Vector3(0.16,h*0.86,0.07),"steel",false,false)
		var story_y := 3.6
		while story_y < h - 1.3:
			b.add_box(at + Vector3.UP * story_y, Vector3(w + 0.045, 0.11, d + 0.045), "dark_steel", false, false)
			b.add_box(at + Vector3.UP * (story_y + 0.07), Vector3(w + 0.065, 0.035, d + 0.065), "trim_metal", false, false)
			story_y += 3.6

func _deck(x: float,z: float,w: float,d: float,top: float) -> void:
	p.add_floating_platform(Vector3(x,top-0.31,z),Vector3(w,0.62,d),"accent_red")

func _ring(center: Vector3, radius: float, vertical: bool, thickness: float) -> void:
	for i: int in 40:
		var a := TAU*i/40
		var d := TAU*(i+1)/40
		var up := Vector3.UP if vertical else Vector3.BACK
		var start := center+(Vector3.RIGHT*cos(a)+up*sin(a))*radius
		var end := center+(Vector3.RIGHT*cos(d)+up*sin(d))*radius
		b.add_beam_between(start,end,Vector2(thickness,thickness),"strip_red" if i%5 else "trim_metal",false)
