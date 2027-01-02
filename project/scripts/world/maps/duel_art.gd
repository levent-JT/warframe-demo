extends RefCounted

# Visual layer only. All playable surfaces come from the shared duel layout.
const SEA := preload("res://shaders/cider_lake_water.gdshader")
const BLUE := "tidal_blue"
const ORANGE := "tidal_orange"
const INK := "tidal_navy"
const SIDES := [-1.0, 1.0]

static func decorate(parent: Node3D, b: MeshBatcher, _p: ArenaPrefabs, font: Font, mats: Dictionary, blocks: Array[Dictionary]) -> void:
	var palette := {BLUE: Color("007fc9"), ORANGE: Color("fc542d"), INK: Color("14354d")}
	for key: String in palette:
		var paint: StandardMaterial3D = mats.accent_red.duplicate()
		paint.albedo_color = palette[key]
		paint.emission = palette[key]
		paint.emission_energy_multiplier = 0.12
		mats[key] = paint
	var floor_mat: StandardMaterial3D = mats.floor
	floor_mat.uv1_scale = Vector3.ONE*.135
	floor_mat.albedo_color = Color("dce6ee")
	var track: StandardMaterial3D = mats.plaza_pad.duplicate()
	track.albedo_color = Color("688299")
	mats["tidal_track"] = track

	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Arial Black", "Arial", "Segoe UI"])
	face.font_weight = 900
	if font: face.fallbacks = [font]
	_deck(b)
	for block in blocks:
		if block.kind not in ["floor", "rim"]:
			_cover(b, block.center, block.size, block.kind, face)
	_quay(b, face)
	_offshore(parent, b)

static func _side(z: float) -> String:
	return BLUE if z > 0.0 else ORANGE

# All deck paint is batched into the static geometry. Keep the two edges
# of the long sightlines readable even from the top of a jump.
static func _deck(b: MeshBatcher) -> void:
	for side: float in SIDES:
		var color := _side(side)
		b.add_box(Vector3(25.4*side,.001,0), Vector3(5.2,.003,84),"tidal_track",false,false)
		b.add_box(Vector3(27.65*side,.004,0), Vector3(.48,.006,84),"grate",false,false)
		b.add_box(Vector3(0,.007,41.65*side), Vector3(55,.006,.48),"grate",false,false)
		b.add_box(Vector3(side*12.7,.003,0), Vector3(4.0,.006,.18), "paint_white", false, false)
		b.add_box(Vector3(0,.003,37.8*side), Vector3(24,.006,8.4), color, false, false)
		b.add_box(Vector3(0,.009,34*side), Vector3(23,.005,.09), "paint_white", false, false)
		for dx: float in SIDES:
			for i in 4:
				var x := dx*(8.5+.72*i)
				b.add_rotated_box(Vector3(x,.009,37.5*side), Vector3(.31,.005,3.7), Vector3(0,dx*side*25,0), "paint_white", false)
			b.add_box(Vector3(dx*22.65,.004,20.8*side), Vector3(.15,.008,41.5), color, false, false)
			b.add_box(Vector3(dx*22.4,.004,20.8*side), Vector3(.075,.008,41.5), "paint_white", false, false)
			for i in range(1,21):
				var length := 1.1 if i%5 == 0 else .42
				b.add_box(Vector3(dx*(22.85+length*.5),.004,i*2*side), Vector3(length,.008,.115), "paint_white", false, false)
			b.add_box(Vector3(dx*11,.003,25.8*side),Vector3(.09,.006,15.6), "paint_white", false, false)
			for i in 3:
				var tip := Vector3(dx*8,.005,(29.2+i*1.24)*side)
				for wing: float in SIDES:
					b.add_beam_between(tip,tip+Vector3(wing*1.1,0,side*.65),Vector2(.28,.008),color,false)
		# A split circle marks midfield and identifies the side after a turn.
		for j in 48:
			var a := Vector3(cos(j*PI/48),0,side*sin(j*PI/48))
			var c := Vector3(cos((j+1)*PI/48),0,side*sin((j+1)*PI/48))
			b.add_beam_between(a*9.35+Vector3.UP*.004,c*9.35+Vector3.UP*.004,Vector2(.21,.008),color,false)
			if j % 4 == 2:
				b.add_beam_between(a*9.64+Vector3.UP*.004,a*10.15+Vector3.UP*.004,Vector2(.14,.008),"paint_white",false)

static func _cover(b: MeshBatcher, c: Vector3, size: Vector3, kind: String, font: Font) -> void:
	var color := _side(c.z) if c.z != 0.0 else INK
	var top := c.y+size.y*.5
	var side_on := size.z > size.x
	var w := maxf(size.x,size.z)
	var deep := minf(size.x,size.z)
	# Flush rubber skirting and enamel coping, with no snagging collision.
	b.add_chamfered_box(Vector3(c.x,.14,c.z), Vector3(size.x+.055,.28,size.z+.055), .045, INK, false, false)
	b.add_chamfered_box(Vector3(c.x,top-.14,c.z), Vector3(size.x+.04,.15,size.z+.04), .025, color, false, false)
	b.add_box(Vector3(c.x,top-.27,c.z), Vector3(size.x+.02,.045,size.z+.02), "steel", false, false)
	for s: float in SIDES:
		var yaw := (90.0 if side_on else 0.0) + (180.0 if s<0 else 0.0)
		var rot := Vector3(0,yaw,0)
		var basis := Basis(Vector3.UP, deg_to_rad(yaw))
		var origin := c + basis.z * deep*.5
		if kind in ["base", "core"]:
			var face := origin + Vector3.UP*.12
			var badge := color if kind == "base" else INK
			b.add_rotated_box(face+basis.z*.006, Vector3(w-.46,top-1.25,.032),rot,badge,false)
			b.add_rotated_box(face+basis.y*(.625-top*.5)+basis.z*.02, Vector3(w-.46,.065,.026),rot,"trim_metal",false)
			if kind == "core" and c.z*s < 0:
				# Inner face of the narrow melee cut.
				for j in 11:
					b.add_rotated_box(face+basis*Vector3(0,(j-5)*.20,.03),Vector3(w-.94,.052,.025),rot,"steel",false)
			else:
				_wordmark(b,face+basis.z*.035,basis,font, "TIDAL" if kind=="core" else ("A  /  01" if c.z>0 else "B  /  02"))
		elif kind == "fin":
			var accent := origin - basis.x*(w*.5-1.1)
			b.add_rotated_box(accent, Vector3(1.6,top-.6,.05),rot,color,false)
			for j in 3:
				b.add_rotated_box(accent+basis*Vector3(0,.15*j-.15,.028),Vector3(1.0,.07,.018),rot,"paint_white",false)
			for j in 7:
				b.add_rotated_box(origin+basis.x*(w*.5-.36-.18*j),Vector3(.072,1.64,.025),rot,"steel",false)
		else:
			var h := top-.61
			for dx: float in SIDES:
				var rib := origin + basis.x*dx*(w*.5-.38)
				b.add_rotated_box(rib,Vector3(.24,h,.045),rot,color,false)
				b.add_rotated_box(rib+basis*Vector3(0,h*.32,.024),Vector3(.16,.055,.018),rot,"soffit_light",false)
			if kind == "wing":
				for j in 4:
					b.add_rotated_box(origin+basis.y*(j*.19-.58),Vector3(3.9,.095,.032),rot,"steel",false)

static func _text(b: MeshBatcher, pos: Vector3, basis: Basis, font: Font, copy: String, em: float) -> void:
	var label := Label3D.new()
	label.text = copy
	label.font = font
	label.font_size = 160
	label.pixel_size = em / label.font_size
	label.outline_size = 0
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.transform = Transform3D(basis,pos)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.detail_root.add_child(label)

static func _wordmark(b: MeshBatcher, pos: Vector3, basis: Basis, font: Font, copy: String) -> void:
	# Three ascending wave crests beside the station name.
	for j in 3:
		var crest := pos+basis*Vector3(-3.6+.48*j,.17*j-.17,0)
		b.add_beam_between(crest+basis*Vector3(-.20,-.48,0),crest+basis*Vector3(.20,.48,0),Vector2(.024,.20),"paint_white",false)
	_text(b,pos+basis.x*.94,basis,font,copy,1.35)

static func _quay(b: MeshBatcher, font: Font) -> void:
	for s: float in SIDES:
		b.add_box(Vector3(s*28.27,1.15,0), Vector3(.52,.12,84),"trim_metal",false,false)
		b.add_box(Vector3(0,1.15,s*42.27), Vector3(57,.12,.52),"trim_metal",false,false)
		for j in range(-35,36,7):
			b.add_box(Vector3(s*28.25,.79,j),Vector3(.54,.62,.13),INK,false,false)
			b.add_box(Vector3(s*28.25,.85,j),Vector3(.55,.22,.12),"soffit_light",false,false)
		for dx: float in SIDES:
			b.add_box(Vector3(dx*28.25,.28,s*21),Vector3(.53,.45,41.96),_side(s),false,false)
			# Floodlights stand beyond the playing surface.
			var foot := Vector3(dx*29,0,s*38)
			b.add_chamfered_box(foot+Vector3.UP*3,Vector3(.86,18,.86),.1,INK,false)
			b.add_box(foot+Vector3(-dx*.43,7,0),Vector3(.045,9,.23),_side(s),false,false)
			b.add_box(foot+Vector3.UP*11.75,Vector3(3.6,.9,.76),INK,false)
			for j in 6:
				b.add_box(foot+Vector3((j-2.5)*.55,11.75,-s*.39),Vector3(.46,.56,.055),"soffit_light",false,false)
		# A low observation gallery behind each spawn, separated by water.
		var front := Vector3(0,0,-s)
		var gallery := Vector3(0,0,58*s)
		b.add_chamfered_box(gallery-Vector3.UP*1.8,Vector3(31,11,12),.6,"concrete",false)
		b.add_chamfered_box(gallery+Vector3.UP*5,Vector3(35,3.1,14),.42,INK,false)
		b.add_chamfered_box(gallery+Vector3.UP*6.85,Vector3(38,1,16),.16,"white_panel",false)
		b.add_box(gallery+Vector3.UP*6.29,Vector3(36,.17,15),_side(s),false)
		for j in range(-8,9):
			b.add_box(gallery+Vector3(j*2,4.95,0)+front*7,Vector3(.1,2.63,.22),"trim_metal",false)
		b.add_box(gallery+Vector3.UP*1.62+front*6,Vector3(25,3.3,.08),INK,false)
		_text(b,gallery+Vector3.UP*1.68+front*6.06,Basis(Vector3.UP,PI if s>0 else 0.0),font,"T I D A L     /     O F F S H O R E",1.25)
		var mast := gallery + Vector3(12*s,7,1.5*s)
		b.add_box(mast,Vector3(5,2.7,5),"steel",false)
		b.add_cylinder_between(mast,mast+Vector3.UP*8,.11,"trim_metal")
		b.add_cylinder_between(mast,mast+Vector3.UP*5,.32,"white_panel")
		b.add_box(mast+Vector3.UP*5,Vector3(4,.3,.48),INK,false)
		b.add_box(mast+Vector3.UP*8,Vector3(.25,.3,.25),ORANGE,false)

# Distinct silhouettes on the two long sides help reorient after an aerial turn.
static func _harbor(b: MeshBatcher) -> void:
	for s: float in SIDES:
		var pier := Vector3(s*80,-3.45,-s*9)
		b.add_chamfered_box(pier,Vector3(9,5,84),.38,"concrete",false,false)
		b.add_box(pier+Vector3.UP*2.5,Vector3(9.1,.45,84.1),INK,false,false)
		for j in range(-36,37,6):
			var bollard := pier + Vector3(-4.55*s,0,j)
			b.add_cylinder_between(bollard-Vector3.UP*2,bollard+Vector3.UP*3,.52,"dark_steel")
			b.add_cylinder_between(bollard+Vector3.UP*2.4,bollard+Vector3.UP*3,.56,"accent_gold")
	# Breakwater beacon on the west side.
	var light := Vector3(-80,-1,32)
	b.add_cylinder_between(light,light+Vector3.UP*4,3,"dark_steel")
	for j in 4:
		b.add_cylinder_between(light+Vector3.UP*(4+j*3),light+Vector3.UP*(7+j*3),2.65-.26*j,ORANGE if j%2 else "white_panel")
	b.add_cylinder_between(light+Vector3.UP*16,light+Vector3.UP*16.6,2.72,INK)
	b.add_cylinder_between(light+Vector3.UP*16.6,light+Vector3.UP*18.3,1.34,"soffit_light")
	b.add_cylinder_between(light+Vector3.UP*18.3,light+Vector3.UP*19.3,1.75,ORANGE)
	b.add_cylinder_between(light+Vector3.UP*19,light+Vector3.UP*22,.085,INK)
	# East maintenance dock and its cable-stayed jib.
	var pivot := Vector3(80,9,-29)
	for s: float in SIDES:
		b.add_beam_between(pivot+Vector3(0,-10,4.2*s),pivot,Vector2(2.6,1.24),INK,false)
	b.add_chamfered_box(pivot,Vector3(4.6,4.2,6.4),.35,"white_panel",false,false)
	b.add_box(pivot+Vector3.UP*.56,Vector3(4.7,1.25,6.46),INK,false,false)
	var tip := pivot+Vector3(0,10,24)
	var tower := pivot+Vector3(0,10,-1)
	b.add_beam_between(pivot+Vector3(0,-2,-5),tip,Vector2(1.46,.95),"accent_gold",false)
	b.add_beam_between(pivot,tower,Vector2(.88,.92),"accent_gold",false)
	b.add_cylinder_between(tower,tip,.092,INK)
	b.add_cylinder_between(tower,pivot+Vector3(0,-2,-5),.1,INK)
	b.add_cylinder_between(tip,tip-Vector3.UP*6,.075,INK)
	b.add_box(tip-Vector3.UP*6,Vector3(.75,1,.75),INK,false,false)

class Rotor extends MeshInstance3D:
	func _process(dt: float) -> void:
		rotate_object_local(Vector3.BACK,dt*.61)

static func _rotor_mesh() -> ArrayMesh:
	var shape := [Vector3(-.4,0,0),Vector3(-.94,4,0),Vector3(.4,19,0),Vector3(.6,19,0),Vector3(.87,4,0),Vector3(.4,0,0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var blade := Basis(Vector3.BACK,i*TAU/3.0)
		for j in [0,1,4, 0,4,5, 1,2,3, 1,3,4]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(blade*shape[j])
	st.index()
	return st.commit()

static func _offshore(parent: Node3D, b: MeshBatcher) -> void:
	_harbor(b)
	var water := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(640,640)
	var shader := ShaderMaterial.new()
	shader.shader = SEA
	shader.set_shader_parameter("shallow_color",Color("1e98a4"))
	shader.set_shader_parameter("deep_color",Color("12526e"))
	shader.set_shader_parameter("foam_color",Color("5aafbf"))
	water.mesh = surface
	water.material_override = shader
	water.position.y = -4.8
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)
	var rotor := _rotor_mesh()
	var enamel := StandardMaterial3D.new()
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	enamel.albedo_color = Color("f2f7fb")
	var axle := Basis(Vector3.UP, .88)
	for p: Vector3 in [Vector3(-72,36,-118),Vector3(-132,39,-148),Vector3(95,40,78),Vector3(55,33,128),Vector3(150,37,20)]:
		var foot := Vector3(p.x,-5,p.z)
		b.add_cylinder_between(foot,foot+Vector3.UP*3.6,5.2,"concrete")
		b.add_cylinder_between(foot,foot+Vector3.UP*7.5,1.6,"accent_gold")
		b.add_cylinder_between(foot,p,1.04,"white_panel")
		b.add_cylinder_between(p-axle.z*3.2,p+axle.z*2.85,1.4,"white_panel")
		var hub := Rotor.new()
		hub.mesh = rotor
		hub.material_override = enamel
		hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub.transform = Transform3D(axle*Basis(Vector3.BACK,p.x),p+axle.z*2.28)
		parent.add_child(hub)
