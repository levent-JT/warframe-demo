extends "res://scripts/world/maps/circuit_layout_base.gd"

func build_stadium(font: Font,index: int,tag: String,spawns: Array) -> void:
	b.add_box(Vector3(0,-0.6,0), Vector3(70,1.2,70),"floor",true,false)
	_add_court_markings()
	# Low skyline lip with high collision bounds for wall hops.
	for wall: int in 4:
		var rot := Basis(Vector3.UP,wall*PI*0.5)
		var width := Vector3(70,0,2) if wall%2==0 else Vector3(2,0,70)
		b.add_box(rot*Vector3(0,3.5,-34),width+Vector3.UP*7,"dark_steel",false)
		b.add_box_collider(rot*Vector3(0,48,-34),width+Vector3.UP*98)
		b.add_box(rot*Vector3(0,7,-34),width+Vector3(0.16,0.19,0.16),"strip_red",false,false)
		b.add_box(rot*Vector3(0,0.01,-31),width-Vector3(1.83,-0.02,1.83),"paint_white",false,false)
		for k: int in range(-4,5):
			var h := 7.8 + (k+wall+6)%3*1.1
			var loc := rot*Vector3(k*7.4,h*0.5,-33)
			b.add_chamfered_box(loc,Vector3(1.2,h,1.2),0.12,"white_panel",true)
			var outside := rot*Vector3(k*12,0,-52-((wall+k+7)*11)%25)
			var rise := 15.0 + float((index*19+k*23+wall*11+130)%31)
			var tw := 9.2 + float((k + wall + 9) % 3) * 1.15
			var td := 9.2 + float((index + k + 8) % 3) * 1.15
			var facade := "skyline_tower" if ((k + wall) % 3) != 0 else "skyline_dark"
			var acc := "accent_red" if ((k + wall) % 2) == 0 else ("strip_cyan" if ((index + k) % 3) == 0 else "")
			p.add_skyline_skyscraper(outside, tw, td, rise, facade, acc, index + k + wall)
		var label := Label3D.new()
		label.font = font
		label.font_size = 112
		label.pixel_size = 0.022
		label.outline_size = 0
		label.text = "%02d   /   %s" % [index,tag]
		label.position = rot*Vector3(0,4.9,-32.26)
		label.basis = rot
		label.modulate = Color("faf2e9")
		label.no_depth_test = false
		b.detail_root.add_child(label)
	for point: Vector3 in spawns:
		var pos := Vector3(point.x,0.013,point.z)
		for i: int in 16:
			var basis := Basis(Vector3.UP,i*TAU/16)
			b.add_rotated_box(pos+basis.z*1.42,Vector3(0.44,0.018,0.083),Vector3(0,i*22.5,0),"paint_white",false)
		for s: float in BOTH:
			var parallel := point.x==0
			var center := pos+Vector3(s*3.8,0,-signf(point.z)*3.6) if parallel else pos+Vector3(-signf(point.x)*3.4,0,s*3.2)
			_block(center.x,center.z,3.8 if parallel else 1.2,1.2 if parallel else 3.4,1.54)

# Crisp athletic plaza court boundary & directional lane trim (strictly visual-only, collide = false).
func _add_court_markings() -> void:
	const Y := 0.006
	const H := 0.012
	const R := 21.5
	# Subtle outer esports court perimeter frame (cleanly inside all 6 spawns)
	for s: float in BOTH:
		b.add_box(Vector3(0.0, Y, s * R), Vector3(R * 2.0, H, 0.14), "paint_slate", false, false)
		b.add_box(Vector3(s * R, Y, 0.0), Vector3(0.14, H, R * 2.0), "paint_slate", false, false)
		# Crisp cardinal entry brand-accent threshold bars
		b.add_box(Vector3(0.0, Y + 0.001, s * R), Vector3(5.2, H, 0.22), "paint_red", false, false)
		b.add_box(Vector3(s * R, Y + 0.001, 0.0), Vector3(0.22, H, 5.2), "paint_red", false, false)
		# Subtle mid-axis directional lane guide dashes leading from outer court toward center
		for step_i: int in 3:
			var dist := 13.8 + float(step_i) * 2.5
			b.add_box(Vector3(0.0, Y, s * dist), Vector3(0.16, H, 1.35), "paint_white", false, false)
			b.add_box(Vector3(s * dist, Y, 0.0), Vector3(1.35, H, 0.16), "paint_white", false, false)
		# Corner court alignment L-brackets + flanking hash ticks
		for t: float in BOTH:
			b.add_box(Vector3(s * (R - 1.5), Y + 0.001, t * R), Vector3(3.0, H, 0.18), "paint_white", false, false)
			b.add_box(Vector3(s * R, Y + 0.001, t * (R - 1.5)), Vector3(0.18, H, 3.0), "paint_white", false, false)
			b.add_box(Vector3(s * R, Y + 0.001, t * 11.5), Vector3(0.75, H, 0.12), "paint_white", false, false)
			b.add_box(Vector3(s * 11.5, Y + 0.001, t * R), Vector3(0.12, H, 0.75), "paint_white", false, false)
	# Subtle inner mid-court zone corner brackets at +-10.5m
	for sx: float in BOTH:
		for sz: float in BOTH:
			b.add_box(Vector3(sx * 9.5, Y, sz * 10.5), Vector3(2.0, H, 0.12), "paint_slate", false, false)
			b.add_box(Vector3(sx * 10.5, Y, sz * 9.5), Vector3(0.12, H, 2.0), "paint_slate", false, false)
