extends SceneTree

# Retain UV islands, hard boundaries and the FBX's original skin weights.
# The GLB has no skeleton, so its 18 material regions are bound here.
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Atelier = preload("res://scripts/characters/atelier.gd")
const SURFACE_FLAGS := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
const WELD_GRID := 100000.0
var tailor: Atelier
var layout: Layout
var native: ArrayMesh
var fine: ArrayMesh
var _native_surfaces: Array[Dictionary] = []
var _fine_surfaces: Array[Dictionary] = []
var verts: PackedVector3Array
var normals: PackedVector3Array
var uvs: PackedVector2Array
var eyelids := PackedVector3Array()
var back_uvs: PackedVector2Array
var colors: PackedColorArray
var tangents: PackedFloat32Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var edges := {}
var boots: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
var limits := {}
var shared := {}
var curvature := 0.0

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("Use a rendering device to read the source FBX expression targets.")
		quit(1)
		return
	var subset := PackedStringArray()
	var folder := "res://assets/models/"
	for arg in OS.get_cmdline_user_args():
		if arg=="--scratch": folder = "res://../tools/godot/localappdata/"
		if arg.begins_with("--only="):
			subset = arg.trim_prefix("--only=").split(",",false)
			for id in subset:
				if id not in Roster.NAMES or id=="runner":
					push_error("Invalid skin id "+id)
					quit(1)
					return
	for id in Roster.NAMES:
		if id=="runner" or (not subset.is_empty() and id not in subset): continue
		match id:
			"jifeng": tailor = load("res://scripts/characters/pilot.gd").new(id)
			"qizou": tailor = load("res://scripts/characters/maestro.gd").new(id)
			_: tailor = Atelier.new(id) if id in Roster.CUSTOM else null
		layout = Layout.new(id)
		native = ArrayMesh.new()
		fine = ArrayMesh.new()
		_native_surfaces.clear()
		_fine_surfaces.clear()
		var obj: Node = load(CharacterRegistry.get_spec(Roster.source(id)).scene_path).instantiate()
		root.add_child(obj)
		shared.clear()
		boots[0].clear()
		boots[1].clear()
		var parts := obj.find_children("*","MeshInstance3D",true,false)
		# Only position is shared. Never weld UV, normal or skin attributes.
		for mi: MeshInstance3D in parts:
			if not mi.visible or not mi.mesh: continue
			for s in mi.mesh.get_surface_count():
				if not tailor or s in [0,1,2,3,4,5,6,7,10,14,16]:
					_count_positions(mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		for mi: MeshInstance3D in parts:
			if not mi.visible or not mi.mesh:
				continue
			var mapped := PackedInt32Array()
			if mi.skin:
				for j in mi.skin.get_bind_count():
					mapped.append(_leaf_bone(mi.skin.get_bind_name(j)))
			for s in mi.mesh.get_surface_count():
				if tailor and s not in [0,1,2,3,4,5,6,7,10,14,16]: continue
				var arrays := mi.mesh.surface_get_arrays(s)
				if tailor and s in [10,16]:
					# Retain only the original gloves and shoes.
					var selected := PackedInt32Array()
					var original: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
					for k in range(0,original.size(),3):
						var p: Vector3 = arrays[0][original[k]]
						if (s==10 and (absf(p.x)>0.308 or p.y<0.40)) or (s==16 and p.y>1.225 and absf(p.x)<0.09):
							selected.append_array(original.slice(k,k+3))
					arrays[Mesh.ARRAY_INDEX] = selected
				eyelids.clear()
				var wink_l := mi.find_blend_shape_by_name("Eye_WinkA_L")
				var wink_r := mi.find_blend_shape_by_name("Eye_WinkA_R")
				if mi.name==&"Face_Eye" or (wink_l>=0 and wink_r>=0):
					var shapes := mi.mesh.surface_get_blend_shape_arrays(s)
					if shapes.size()<2 or wink_l<0 or wink_r<0:
						push_error("Missing blink blend shapes on "+str(mi.name))
						quit(1)
						return
					for v in arrays[0].size():
						eyelids.append(shapes[wink_l][0][v]+shapes[wink_r][0][v]-2.0*arrays[0][v])
				_surface(arrays,s,str(mi.name),mapped)
		if layout.small: _liner()
		if tailor:
			var garment := tailor.cut()
			_count_positions(garment[Mesh.ARRAY_VERTEX])
			_surface(garment,0,"Atelier",PackedInt32Array())
		if id=="aha":
			_head_support_from_staged(_native_surfaces)
		_commit_mesh(native,_native_surfaces)
		_commit_mesh(fine,_fine_surfaces)
		obj.free()
		for side in 2:
			var key := "boot_support_%d"%side
			var points := _boot_support(boots[side])
			native.set_meta(key,points)
			fine.set_meta(key,points)
		for mesh in [native,fine]:
			var file: String = folder+id+("_detail" if mesh==fine else "_play")+".res"
			var total := 0
			for s in mesh.get_surface_count():
				total += mesh.surface_get_array_index_len(s)/3
			print(file," ",total," triangles / ",layout.names.size()," joints")
			if ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(1)
				return
	quit()

func _count_positions(points: PackedVector3Array) -> void:
	for p in points:
		shared[p] = shared.has(p)

func _leaf_bone(label: String) -> int:
	if layout.bindings.has(label): return layout.bindings[label]
	if layout.wide_drape and (label.begins_with("Ribbon") or label.begins_with("Coat") or label.begins_with("Back")):
		return layout.slots["Back0" if label.contains("0") else "Back1"]
	var side := 6 if (label.contains(" R ") or label.begins_with("R_")) else 0
	if label.contains("Thigh") or label.contains("Trouser"): return side+3
	if label.contains("Calf"): return side+4
	if label.contains("Foot") or label.contains("Toe") or label.contains("LetS") and not label.ends_with("A11"): return side+5
	if label.contains("Sleeve") or label.contains("UpperArm"): return side+6
	if label.contains("Forearm") or label.contains("LetS"): return side+7
	if label.contains("Finger") or label.contains("Hand"): return side+8
	if label.contains("Pelvis") or label=="Bip001 Spine": return 0
	if label.contains("Spine") or label.contains("Clavicle"): return 1
	return 2

func _write(i: int,a: int,b:=0,t:=0.0) -> void:
	joints[4*i] = a
	joints[4*i+1] = b
	weights[4*i] = 1.0-t
	weights[4*i+1] = t
	weights[4*i+2] = 0.0
	weights[4*i+3] = 0.0

func _pair(row: Dictionary,start: int,t: float,amount: float,base: int,count: int) -> void:
	t = clampf(t,-1.0,count-1.0)
	var j := floori(t)
	var a := start+j if j>=0 else base
	var b := start+mini(j+1,count-1)
	var blend := t-j
	row[a] = row.get(a,0.0)+amount*(1-blend)
	row[b] = row.get(b,0.0)+amount*blend

func _row(i: int,row: Dictionary) -> void:
	var ofs := i*4
	var sum := 0.0
	for j: int in row:
		var w: float = row[j]
		if w<=0.00001: continue
		var k := ofs+3
		if weights[k]>=w: continue
		while k>ofs and weights[k-1]<w:
			weights[k] = weights[k-1]
			joints[k] = joints[k-1]
			k -= 1
		joints[k] = j
		weights[k] = w
	for t in 4: sum += weights[ofs+t]
	if sum<0.0001:
		_write(i,0)
		return
	for t in 4: weights[ofs+t] /= sum

func _violet(i: int,s: int) -> void:
	var v := verts[i]
	var x := absf(v.x)
	var y := v.y
	var z := v.z
	var k := "0" if v.x>0 else "1"
	var off := 0 if v.x>0 else 6
	var w := {}
	if s==20 or s==21:
		off = 0 if s==20 else 6
		s = 14
	if s<8 or (s==10 and y>1.294) or (s==16 and y>1.286):
		_write(i,2)
	elif s==8:
		var a := smoothstep(0.073,0.087,x)*smoothstep(0.0,0.053,z)
		_pair(w,layout.slots["Bang"+k],(1.366-y)/0.065,a,2,2)
		w[2] = w.get(2,0.0)+1.0-a
		_row(i,w)
	elif s==9:
		# The two sides of a curtain share a strip across the parting.
		# Keep a bound ponytail on a single chain even if a wisp crosses X=0.
		if tailor:
			if tailor.style in [2,3,4,5]:
				var blend := smoothstep(-0.069,0.069,v.x)
				_pair(w,layout.slots["Tail0"],(1.406-y)/0.105,blend,2,6)
				_pair(w,layout.slots["Tail1"],(1.406-y)/0.105,1.0-blend,2,6)
			else:
				_pair(w,layout.slots["Tail0"],(1.406-y)/0.105,1.0,2,6)
		else:
			# Keqing: 2 layered inner/outer XPBD hair strands per twintail (TailL0/L1, TailR0/R1)
			var pref := "TailL" if v.x>=0.0 else "TailR"
			var u := layout.project_strand_t("TailL0",6,v)
			var x_in := layout.sample_strand_abs_x("TailL0",6,u)
			var x_out := layout.sample_strand_abs_x("TailL1",6,u)
			var fo := clampf((x-x_in)/maxf(0.015,x_out-x_in),0.0,1.0)
			_pair(w,layout.slots[pref+"0"],u,1.0-fo,2,6)
			_pair(w,layout.slots[pref+"1"],u,fo,2,6)
		_row(i,w)
	elif s==13 or (s==15 and z< -0.093):
		if tailor:
			var f := smoothstep(-0.063,0.063,v.x)
			for side in 2:
				var u := f if side==0 else 1.0-f
				if s==13:
					_pair(w,layout.slots["Ribbon"+str(side)],(1.013-y)/0.09,u,1,4)
				else:
					_pair(w,layout.slots["Coat"+str(side)],(-z-0.145)/0.086,u,1,4)
		elif s==13:
			# Keqing: 2 completely separate 5-link XPBD waist ribbons (zero x=0 cross-bleed!)
			var r_slot := "Ribbon0" if v.x>=0.0 else "Ribbon1"
			var t_r := layout.project_strand_t(r_slot,5,v)
			_pair(w,layout.slots[r_slot],t_r,1.0,1,5)
		else:
			# Keqing: unified 3x5 open 2D XPBD lotus-cloak sheet (zero center-seam tearing!)
			var cloak_w := smoothstep(-0.093,-0.138,z)
			if cloak_w<0.999: w[1] = 1.0-cloak_w
			if cloak_w>0.001:
				var uv := layout.project_sheet_uv("Cloak",v,true)
				_add_sheet_weights(w,layout.slots["Cloak"],3,5,uv.x,uv.y,cloak_w)
		_row(i,w)
	elif s==17 and layout.grid>=0:
		if tailor:
			var angle := fposmod(atan2(back_uvs[i].x,back_uvs[i].y),TAU)*Layout.COLUMNS/TAU
			var vertical := clampf((Layout.WAIST-y)/Layout.RISE,0,Layout.ROWS-1)
			var j := mini(floori(vertical),Layout.ROWS-2)
			for side in 2:
				var column := (floori(angle)+side)%Layout.COLUMNS
				var base := layout.grid + j*Layout.COLUMNS + column
				var fac := angle-floorf(angle)
				var weight := fac if side else 1.0-fac
				w[base] = weight*(1.0-(vertical-j))
				w[base+Layout.COLUMNS] = weight*(vertical-j)
		else:
			# Keqing: 16x4 periodic PBD pleated skirt with smooth barycentric waist blend!
			var skirt_w := smoothstep(1.015,0.945,y)
			if skirt_w<0.999:
				w[0] = 1.0-skirt_w
			if skirt_w>0.001:
				_add_panel_weights(w,v,skirt_w)
		_row(i,w)
	elif s==17:
		var left := smoothstep(-0.104,0.104,v.x)
		var front := smoothstep(-0.04,0.108,z)
		for side in 2:
			var u := left if side==0 else 1.0-left
			_pair(w,layout.slots["Front"+str(side)],(0.879-y)/0.102,u*front,0,2)
			_pair(w,layout.slots["Back"+str(side)],(0.879-y)/0.102,u*(1.0-front),0,2)
		_row(i,w)
	elif s==14 or (s==10 and y<0.42):
		if y>0.68: _write(i,off+3,0,smoothstep(0.718,0.864,y))
		elif y>0.26: _write(i,off+4,off+3,smoothstep(0.404,0.508,y))
		else: _write(i,off+5,off+4,smoothstep(0.088,0.146,y))
	elif s==19 or s==15 or (s==16 and x>0.14) or (s==10 and x>0.305):
		var d := (x-0.122)*0.67+(1.159-y)*0.742
		if d<0.12 or s==15: _write(i,1,off+6,smoothstep(-0.018,0.067,d))
		elif d<0.274: _write(i,off+6,off+7,smoothstep(0.154,0.23,d))
		else: _write(i,off+7,off+8,smoothstep(0.308,0.375,d))
	elif y>1.19:
		if tailor and tailor.style==5 and s==18 and z< -0.135: _write(i,1)
		else: _write(i,1,2,smoothstep(1.217,1.279,y))
	else: _write(i,0,1,smoothstep(0.899,1.105,y))

func _bind_fingers() -> void:
	var start := layout.names.size()-8
	for i in verts.size():
		var hand := 8 if verts[i].x>0 else 14
		var side := 0 if hand==8 else 1
		var original := 0.0
		for t in 4:
			if joints[4*i+t]==hand: original += weights[4*i+t]
		if original<0.5: continue
		var local := layout.rest_axis[hand]*(verts[i]-layout.pivots[hand])
		var reach := -local.z
		var first := 0.048 if layout.small else (0.062 if layout.scale==1.0 else 0.058)
		var step := 0.026 if layout.small else (0.036 if layout.scale==1.0 else 0.033)
		if reach<first-0.016 or local.y>0.041 or local.y< -0.052 or absf(local.x)>0.047:
			continue
		var finger := 1 if local.y>(0.013 if layout.small else 0.016) else 0
		var base := start+side*4+finger*2
		if reach<first+step*0.5:
			_write(i,hand,base,smoothstep(first-0.016,first+0.012,reach))
		else:
			_write(i,base,base+1,smoothstep(first+step*0.5,first+step*1.4,reach))

func _uf_find(par: PackedInt32Array,a: int) -> int:
	var r := a
	while par[r]!=r:
		r = par[r]
	var cur := a
	while par[cur]!=r:
		var nxt := par[cur]
		par[cur] = r
		cur = nxt
	return r

func _add_sheet_weights(row: Dictionary,slot_base: int,cols: int,rows: int,fx: float,fy: float,amount: float) -> void:
	if amount<=0.00001: return
	var u := clampf(fx,0.0,1.0)*float(cols-1)
	var v := clampf(fy,0.0,float(rows-1))
	var c0 := mini(floori(u),cols-2)
	var r0 := mini(floori(v),rows-2)
	var wu := u-float(c0)
	var wv := v-float(r0)
	var b00 := slot_base+r0*cols+c0
	var b01 := b00+1
	var b10 := b00+cols
	var b11 := b10+1
	row[b00] = row.get(b00,0.0)+amount*(1.0-wu)*(1.0-wv)
	row[b01] = row.get(b01,0.0)+amount*wu*(1.0-wv)
	row[b10] = row.get(b10,0.0)+amount*(1.0-wu)*wv
	row[b11] = row.get(b11,0.0)+amount*wu*wv

func _add_panel_weights(row: Dictionary,p: Vector3,amount: float) -> void:
	if amount<=0.00001: return
	var ang_rad := fposmod(atan2(p.x,p.z-layout.panel_center_z),TAU)
	var angle := ang_rad*Layout.COLUMNS/TAU
	var bot_y := layout.panel_bottom_at(ang_rad)
	var vertical := clampf((layout.panel_top-p.y)/maxf(0.05,layout.panel_top-bot_y)*(Layout.ROWS-1.0),0.0,Layout.ROWS-1.0)
	var j := mini(floori(vertical),Layout.ROWS-2)
	var fy := vertical-float(j)
	var c0 := floori(angle)%Layout.COLUMNS
	var c1 := (c0+1)%Layout.COLUMNS
	var fx := angle-floorf(angle)
	var b00 := layout.grid+j*Layout.COLUMNS+c0
	var b01 := layout.grid+j*Layout.COLUMNS+c1
	var b10 := b00+Layout.COLUMNS
	var b11 := b01+Layout.COLUMNS
	var rigid_cnt := row.size()
	if rigid_cnt==0:
		# Full 4-bone bilinear quad when no rigid bone competes for top-4 slots
		row[b00] = row.get(b00,0.0)+amount*(1.0-fx)*(1.0-fy)
		row[b01] = row.get(b01,0.0)+amount*fx*(1.0-fy)
		row[b10] = row.get(b10,0.0)+amount*(1.0-fx)*fy
		row[b11] = row.get(b11,0.0)+amount*fx*fy
	elif rigid_cnt==1:
		# 3-bone barycentric Panel triangle + 1 rigid bone = exact 4 bones (ZERO discrete Top-4 bone drops!)
		if fx+fy<=1.0:
			row[b00] = row.get(b00,0.0)+amount*(1.0-fx-fy)
			row[b01] = row.get(b01,0.0)+amount*fx
			row[b10] = row.get(b10,0.0)+amount*fy
		else:
			row[b11] = row.get(b11,0.0)+amount*(fx+fy-1.0)
			row[b01] = row.get(b01,0.0)+amount*(1.0-fy)
			row[b10] = row.get(b10,0.0)+amount*(1.0-fx)
	else:
		# 2-bone vertical linear column + 2 rigid bones = exact 4 bones
		var col := c0 if fx<0.5 else c1
		var b_top := layout.grid+j*Layout.COLUMNS+col
		row[b_top] = row.get(b_top,0.0)+amount*(1.0-fy)
		row[b_top+Layout.COLUMNS] = row.get(b_top+Layout.COLUMNS,0.0)+amount*fy

func _smooth_elation_cloth(label: String,idx: PackedInt32Array) -> void:
	# Decoupled Aha Cloth Skinning (Single Source of Truth from AvatarLayout):
	# - Outfit upper mini-skirt & wide front-side petal: 16x4 periodic PBD Panel (barycentric Chest blend!)
	# - Outfit hanging rear shells (y < 0.720): TailCoatL (2x6), TailCoatR (2x6), Bustle (2x5)
	# - Outfit narrow side diamond ribbons (y < 0.645 & z < 0.055): SashL/R (5-link XPBD strands)
	# - Hair: 6 layered independent XPBD strands (HairL0..2, HairR0..2)
	if label=="Outfit" and layout.grid>=0:
		var n := verts.size()
		var is_cloth := PackedByteArray()
		is_cloth.resize(n)
		var cloth_ws := PackedFloat32Array()
		cloth_ws.resize(n)
		var rigid_maps: Array[Dictionary] = []
		rigid_maps.resize(n)
		for i in n:
			var cw := 0.0
			var rm := {}
			for t in 4:
				var b := joints[4*i+t]
				var w := weights[4*i+t]
				if w<=0.00001: continue
				if b>=15 and b<layout.names.size()-8:
					cw += w
				else:
					rm[b] = rm.get(b,0.0)+w
			cloth_ws[i] = cw
			rigid_maps[i] = rm
			is_cloth[i] = 1 if (cw>0.001 and verts[i].y<0.735) else 0
		# Welded-position Union-Find over hanging cloth shells below y = 0.735
		var key_to_id := {}
		var vid := PackedInt32Array()
		vid.resize(n)
		for i in n:
			if is_cloth[i]==0:
				vid[i] = -1
				continue
			var p := verts[i]
			var key := Vector3i(roundi(p.x*2000.0),roundi(p.y*2000.0),roundi(p.z*2000.0))
			if not key_to_id.has(key):
				key_to_id[key] = key_to_id.size()
			vid[i] = key_to_id[key]
		var par := PackedInt32Array()
		par.resize(key_to_id.size())
		for u in par.size(): par[u] = u
		for k in range(0,idx.size(),3):
			var ia := idx[k]; var ib := idx[k+1]; var ic := idx[k+2]
			var va := vid[ia]; var vb := vid[ib]; var vc := vid[ic]
			if va>=0 and vb>=0:
				var ra := _uf_find(par,va); var rb := _uf_find(par,vb)
				if ra!=rb: par[ra] = rb
			if vb>=0 and vc>=0:
				var rb := _uf_find(par,vb); var rc := _uf_find(par,vc)
				if rb!=rc: par[rb] = rc
			if va>=0 and vc>=0:
				var ra := _uf_find(par,va); var rc := _uf_find(par,vc)
				if ra!=rc: par[ra] = rc
		# Classify each entire physical shell cleanly:
		# 0=Panel(front hem), 1=TailCoatL, 2=TailCoatR, 3=Bustle, 4=SashL, 5=SashR
		var stats := {}
		for i in n:
			if vid[i]<0: continue
			var r := _uf_find(par,vid[i])
			var p := verts[i]
			if not stats.has(r):
				stats[r] = [0.0,0.0,0.0,1e9,1e9,0.0,0]
			var st: Array = stats[r]
			st[0] += p.x; st[1] += p.z
			st[2] = maxf(st[2],absf(p.x))
			st[3] = minf(st[3],p.y)
			st[4] = minf(st[4],p.z)
			st[6] += 1
		var shell_cls := {}
		for r: int in stats:
			var st: Array = stats[r]
			var cnt := maxf(1.0,float(st[6]))
			var ax: float = st[0]/cnt
			var az: float = st[1]/cnt
			var max_x: float = st[2]
			var min_y: float = st[3]
			var min_z: float = st[4]
			if az>-0.15 and max_x>0.14:
				shell_cls[r] = 4 if ax>=0.0 else 5 # SashL / SashR
			elif az>0.08:
				shell_cls[r] = 0 # Front mini-skirt hem stays on Panel
			elif min_y<0.25 or min_z<-0.45:
				shell_cls[r] = 1 if ax>=0.0 else 2 # TailCoatL / TailCoatR
			else:
				shell_cls[r] = 3 # Bustle (+ attached corner bells/tassels!)
		var slot_tl: int = layout.slots["TailCoatL"]
		var slot_tr: int = layout.slots["TailCoatR"]
		var slot_bu: int = layout.slots["Bustle"]
		var slot_sl: int = layout.slots["SashL"]
		var slot_sr: int = layout.slots["SashR"]
		for i in n:
			var cw := cloth_ws[i]
			if cw<=0.001: continue
			var p := verts[i]
			var row: Dictionary = rigid_maps[i].duplicate()
			var cls := 0
			if vid[i]>=0:
				cls = shell_cls[_uf_find(par,vid[i])]
			var sub_w := 0.0
			if cls in [1,2,3]:
				# Smooth 45 mm hem transition right around panel_bottom (0.700)
				sub_w = smoothstep(0.720,0.675,p.y)
			elif cls in [4,5]:
				# Keep wide front-side skirt petal (y > 0.645 or z > 0.055) cleanly on Panel!
				# Only transition into SashL/R below y = 0.645 where the narrow diamond ribbon begins.
				sub_w = smoothstep(0.645,0.575,p.y)*smoothstep(0.065,0.020,p.z)
			if sub_w<0.999:
				_add_panel_weights(row,p,cw*(1.0-sub_w))
			if sub_w>0.001:
				var sw := cw*sub_w
				match cls:
					1:
						var uv := layout.project_sheet_uv("TailCoatL",p)
						_add_sheet_weights(row,slot_tl,2,6,uv.x,uv.y,sw)
					2:
						var uv := layout.project_sheet_uv("TailCoatR",p)
						_add_sheet_weights(row,slot_tr,2,6,uv.x,uv.y,sw)
					3:
						var uv := layout.project_sheet_uv("Bustle",p)
						_add_sheet_weights(row,slot_bu,2,5,uv.x,uv.y,sw)
					4:
						var t_s := clampf(layout.project_strand_t("SashL",5,p),0.0,4.0)
						_pair(row,slot_sl,t_s,sw,slot_sl,5)
					5:
						var t_s := clampf(layout.project_strand_t("SashR",5,p),0.0,4.0)
						_pair(row,slot_sr,t_s,sw,slot_sr,5)
			for t in 4:
				joints[4*i+t] = 0
				weights[4*i+t] = 0.0
			_row(i,row)
	elif label=="Hair":
		# 6 layered independent XPBD strands projected directly from AvatarLayout pivots
		for i in verts.size():
			var p := verts[i]
			if p.y>1.515:
				_write(i,2)
				continue
			var w := {}
			var front := smoothstep(0.004,0.042,p.z)*smoothstep(1.515,1.455,p.y)
			if front>0.001:
				var k := "0" if p.x>=0.0 else "1"
				_pair(w,layout.slots["Bang"+k],(1.48-p.y)/0.19,front,2,2)
			var back := 1.0-front
			if back>0.001:
				var u := layout.project_strand_t("HairL0",6,p)
				var ax := absf(p.x)
				var x_in := layout.sample_strand_abs_x("HairL0",6,u)
				var x_mid := layout.sample_strand_abs_x("HairL1",6,u)
				var x_out := layout.sample_strand_abs_x("HairL2",6,u)
				var part_w := 0.045*smoothstep(1.36,1.48,p.y)
				var left := (1.0 if p.x>=0.0 else 0.0) if part_w<0.001 else smoothstep(-part_w,part_w,p.x)
				for side_i in 2:
					var sw := back*(left if side_i==0 else 1.0-left)
					if sw<=0.001: continue
					var pref := "HairL" if side_i==0 else "HairR"
					if ax<=x_mid:
						var fm := clampf((ax-x_in)/maxf(0.015,x_mid-x_in),0.0,1.0)
						_pair(w,layout.slots[pref+"0"],u,sw*(1.0-fm),2,6)
						_pair(w,layout.slots[pref+"1"],u,sw*fm,2,6)
					else:
						var fo := clampf((ax-x_mid)/maxf(0.015,x_out-x_mid),0.0,1.0)
						_pair(w,layout.slots[pref+"1"],u,sw*(1.0-fo),2,6)
						_pair(w,layout.slots[pref+"2"],u,sw*fo,2,6)
			for t in 4:
				joints[4*i+t] = 0
				weights[4*i+t] = 0.0
			_row(i,w)

func _smooth_nahida_cloth() -> void:
	# Re-project Nahida's FBX skirt/amice/ponytail weights onto:
	# - 16x4 periodic PBD lotus-petal bell skirt (unifies Body1 + Body2 + Body0 hem bells!)
	# - 5x5 open 2D XPBD botanical LeafCape (Body3 + shoulder leaf collar)
	# - 6-link XPBD emerald side ponytail (Pony0..5)
	var cape_slot: int = layout.slots["LeafCape"]
	var pony_slot: int = layout.slots["Pony"]
	var hem_bones := {}
	for nm in ["Back0","Back1","Front0","Front1"]:
		var s0: int = layout.slots[nm]
		hem_bones[s0] = true
		hem_bones[s0+1] = true
	for i in verts.size():
		var skirt_w := 0.0
		var cape_w := 0.0
		var pony_w := 0.0
		var row := {}
		for t in 4:
			var b := joints[4*i+t]
			var w := weights[4*i+t]
			if w<=0.00001: continue
			if b==cape_slot:
				cape_w += w
			elif hem_bones.has(b):
				skirt_w += w
			elif b>=pony_slot and b<pony_slot+6:
				pony_w += w
			else:
				row[b] = row.get(b,0.0)+w
		if skirt_w<=0.001 and cape_w<=0.001 and pony_w<=0.001:
			continue
		var p := verts[i]
		if skirt_w>0.001:
			_add_panel_weights(row,p,skirt_w)
		if cape_w>0.001:
			var uv := layout.project_sheet_uv("LeafCape",p)
			_add_sheet_weights(row,cape_slot,5,5,uv.x,uv.y,cape_w)
		if pony_w>0.001:
			var t_p := layout.project_strand_t("Pony",6,p)
			_pair(row,pony_slot,t_p,pony_w,2,6)
		for t in 4:
			joints[4*i+t] = 0
			weights[4*i+t] = 0.0
		_row(i,row)

# Store the rigid head's upper support points once. This includes the
# extremities of hats and earpieces, independent of texture or hairstyle.
func _head_support() -> void:
	var crown := PackedVector3Array()
	for i in verts.size():
		if verts[i].y>1.32 and joints[i*4]==2 and weights[i*4]>.999:
			crown.append(verts[i])
	var pins := PackedVector3Array()
	for j in 6:
		var angle := j*PI/10.
		for k in (1 if j==5 else 24):
			var a := k*TAU/24.
			var direction := Vector3(cos(a)*cos(angle),sin(angle),sin(a)*cos(angle))
			var furthest := -INF
			var pin := Vector3.ZERO
			for p in crown:
				var d := direction.dot(p)
				if d>furthest:
					pin = p
					furthest = d
			if pin not in pins: pins.append(pin)
	native.set_meta("head_support",pins)
	fine.set_meta("head_support",pins)

func _head_support_from_staged(staged: Array[Dictionary]) -> void:
	var crown := PackedVector3Array()
	for entry in staged:
		var lbl: String = entry["label"]
		if lbl not in ["Hair0","Outfit0","Face0"]: continue
		var arr: Array = entry["arrays"]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var js: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for i in vs.size():
			if vs[i].y>1.38 and js[i*4]==2 and ws[i*4]>.99:
				crown.append(vs[i])
	if crown.is_empty(): return
	var pins := PackedVector3Array()
	for j in 6:
		var angle := j*PI/10.
		for k in (1 if j==5 else 24):
			var a := k*TAU/24.
			var direction := Vector3(cos(a)*cos(angle),sin(angle),sin(a)*cos(angle))
			var furthest := -INF
			var pin := Vector3.ZERO
			for p in crown:
				var d := direction.dot(p)
				if d>furthest:
					pin = p
					furthest = d
			if pin not in pins: pins.append(pin)
	native.set_meta("head_support",pins)
	fine.set_meta("head_support",pins)

# Sample extreme points of each shoe, including separate soles, heels
# and toes. Both LODs use the same contact shape when switching quality.
func _boot_support(vertices: PackedVector3Array) -> PackedVector3Array:
	var pins := PackedVector3Array()
	if vertices.is_empty(): return pins
	for j in 9:
		var angle := j*PI/16.
		for k in (1 if j==8 else 24):
			var a := k*TAU/24.
			var direction := Vector3(cos(a)*cos(angle),-sin(angle),sin(a)*cos(angle))
			var best := -INF
			var pin := Vector3.ZERO
			for v in vertices:
				var extent := direction.dot(v)
				if extent>best:
					best = extent
					pin = v
			if pin not in pins: pins.append(pin)
	return pins

func _surface(src: Array,s: int,label: String,mapped: PackedInt32Array) -> void:
	verts = src[Mesh.ARRAY_VERTEX]
	normals = src[Mesh.ARRAY_NORMAL]
	uvs = src[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	back_uvs = src[Mesh.ARRAY_TEX_UV2] if src[Mesh.ARRAY_TEX_UV2]!=null else uvs.duplicate()
	var seam := PackedByteArray()
	for p in verts: seam.append(int(shared[p]))
	if tailor and label=="Keqing" and (s<8 or s in [10,14,16]):
		for j in verts.size():
			back_uvs[j] = Vector2(verts[j].x,verts[j].y)
			if s<8: verts[j] = tailor.face(verts[j])
	colors = src[Mesh.ARRAY_COLOR] if src[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
	tangents = src[Mesh.ARRAY_TANGENT] if src[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
	joints.clear()
	weights.clear()
	joints.resize(verts.size()*4)
	weights.resize(verts.size()*4)
	joints.fill(0)
	weights.fill(0.0)
	if mapped.size():
		var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
		var skin: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
		# Several source leaf bones can map to the same rig joint.
		# Merge before choosing four influences and normalizing them.
		var stride := bones.size()/verts.size()
		for i in verts.size():
			var row := {}
			for j in range(i*stride,(i+1)*stride):
				if skin[j]<=0.: continue
				var bone := mapped[bones[j]]
				row[bone] = row.get(bone,0.)+skin[j]
			_row(i,row)
	else:
		for i in verts.size():
			_violet(i,tailor.regions[i] if label=="Atelier" else s)
	if label=="Atelier":
		_head_support()
		preload("atelier_occlusion.gd").bake(verts,normals,idx,colors)
	if layout.wide_drape and label in ["Outfit","Hair"]:
		_smooth_elation_cloth(label,idx)
	if layout.small and label=="Body":
		_smooth_nahida_cloth()
	if label=="Body" and s==1 or label=="Keqing" and s==10 or label in ["Skin","Outfit"]:
		_bind_fingers()
	_ensure_tangents()
	curvature = 0.59 if (label in ["Body","Skin","Outfit","Hair"] or label=="Keqing" and s>=8) else 0.10
	idx = _prepare_edges(idx,seam)
	_stage(_native_surfaces,idx,label+str(s))
	edges.clear()
	var out := PackedInt32Array()
	for i in range(0,idx.size(),3):
		var a := idx[i]
		var b := idx[i+1]
		var c := idx[i+2]
		var ab := _mid(a,b)
		var bc := _mid(b,c)
		var ca := _mid(c,a)
		out.append_array(PackedInt32Array([a,ab,ca,ab,b,bc,ca,bc,c,ab,bc,ca]))
	_stage(_fine_surfaces,out,label+str(s))
	var seen := PackedByteArray()
	seen.resize(verts.size())
	for i in out:
		if seen[i] or verts[i].y>.17 or weights[i*4]<.997: continue
		seen[i] = 1
		if joints[i*4]==5: boots[0].append(verts[i])
		if joints[i*4]==11: boots[1].append(verts[i])

# UV cuts and hard edges have separate indices, frequently in different
# material slots. Keep their midpoints on the chord so the two sides meet.
# Bound the displacement of interior edges by the smaller incident
# altitude. Skinny triangles near hems cannot sustain a full projection.
func _prepare_edges(idx: PackedInt32Array,seam: PackedByteArray) -> PackedInt32Array:
	limits.clear()
	var kept := PackedInt32Array()
	for k in range(0,idx.size(),3):
		var a := verts[idx[k]]
		var b := verts[idx[k+1]]
		var c := verts[idx[k+2]]
		var area := (b-a).cross(c-a).length()
		if area<1.e-12: continue
		var longest := sqrt(maxf(a.distance_squared_to(b),maxf(b.distance_squared_to(c),c.distance_squared_to(a))))
		var bound := minf(.0019*curvature,.15*area/longest)
		for t in 3:
			var x := idx[k+t]
			var y := idx[k+(t+1)%3]
			var key := Vector2i(mini(x,y),maxi(x,y))
			# One incident face is a boundary. Three or more form a
			# non-manifold crease. Only two-sided edges may bow outward.
			var prior: float = limits.get(key,0.)
			if seam[x] and seam[y]: limits[key] = 0.
			elif not limits.has(key): limits[key] = -bound
			elif prior<0.: limits[key] = minf(-prior,bound)
			else: limits[key] = 0.
			kept.append(x)
	return kept

# Phong edge projection rounds silhouettes and adds samples across joints.
# The displacement limit protects sharp hems, eyelids and small accessories.
func _mid(a: int,b: int) -> int:
	var key := Vector2i(mini(a,b),maxi(a,b))
	if edges.has(key): return edges[key]
	var i := verts.size()
	edges[key] = i
	var d := verts[b]-verts[a]
	var n := normals[a]
	var m := normals[b]
	var q := (m*m.dot(d)-n*n.dot(d))*0.25
	var smooth := smoothstep(0.38,0.95,m.dot(n))
	var shift := q.limit_length(.0019)*curvature*smooth
	verts.append((verts[a]+verts[b])*0.5+shift.limit_length(maxf(0.,limits[key])))
	var normal := (m+n).normalized() if m.dot(n)> -0.99 else n
	if normal.length_squared()<1.e-12: normal = Vector3.UP
	normals.append(normal)
	uvs.append((uvs[a]+uvs[b])*0.5)
	back_uvs.append((back_uvs[a]+back_uvs[b])*0.5)
	if eyelids.size(): eyelids.append((eyelids[a]+eyelids[b])*0.5)
	if colors.size(): colors.append(colors[a].lerp(colors[b],0.5))
	if tangents.size():
		# Restore an orthonormal shading frame after interpolation, without
		# averaging the handedness sign across a mirrored UV boundary.
		var left := Vector3(tangents[4*a],tangents[4*a+1],tangents[4*a+2])
		var right := Vector3(tangents[4*b],tangents[4*b+1],tangents[4*b+2])
		var tangent := (left+right).slide(normal)
		if tangent.length_squared()<1.e-8: tangent = left.slide(normal)
		if tangent.length_squared()<1.e-8:
			tangent = _fallback_tangent(normal)
		else:
			tangent = normal.cross(tangent).cross(normal).normalized()
		var hand := -1.0 if tangents[4*a+3]<0.0 else 1.0
		tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,hand]))
	var w := {}
	for v: int in [a,b]:
		for j in 4:
			var x := 4*v+j
			var id := joints[x]
			w[id] = w.get(id,0.0)+weights[x]
	for j in 4:
		joints.append(0)
		weights.append(0.0)
	_row(i,w)
	return i

func _fallback_tangent(n: Vector3) -> Vector3:
	var ref := Vector3.UP if absf(n.y)<0.9 else Vector3.RIGHT
	var t := n.cross(ref)
	if t.length_squared()<1.e-10: t = n.cross(Vector3.FORWARD)
	return t.normalized()

func _ensure_tangents() -> void:
	var count := verts.size()
	var has_existing := tangents.size()==count*4
	if not has_existing:
		tangents.resize(count*4)
	for i in count:
		var n := normals[i]
		if n.is_finite() and n.length_squared()>1.e-12:
			n = n.normalized()
		else:
			n = Vector3.UP
		normals[i] = n
		var t: Vector3
		var hand := 1.0
		if has_existing:
			t = Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
			if not t.is_finite():
				t = _fallback_tangent(n)
			else:
				t = t.slide(n)
				t = _fallback_tangent(n) if t.length_squared()<1.e-8 else t.normalized()
			hand = -1.0 if tangents[4*i+3]<0.0 else 1.0
		else:
			t = _fallback_tangent(n)
		tangents[4*i] = t.x
		tangents[4*i+1] = t.y
		tangents[4*i+2] = t.z
		tangents[4*i+3] = hand

static func _pos_key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x*WELD_GRID),roundi(p.y*WELD_GRID),roundi(p.z*WELD_GRID))

static func _is_global_weld_surface(label: String) -> bool:
	if label in ["AthleticLayer","Face_Eye","Brow","Eyelash0","EyeSclera0","EyeIris0","EyeHighlight0","EyeSparkle0","EyeShadow0","Mouth0"]:
		return false
	if label in ["Keqing1","Keqing2","Keqing3","Keqing4","Keqing5","Keqing6","Keqing7"]:
		return false
	return true

func _accumulate_surface_normals(
	verts_arr: PackedVector3Array,
	norms_arr: PackedVector3Array,
	idx_arr: PackedInt32Array,
	primary: Dictionary,
	secondary: Dictionary
) -> void:
	for k in range(0,idx_arr.size(),3):
		var ia := idx_arr[k]
		var ib := idx_arr[k+1]
		var ic := idx_arr[k+2]
		var va := verts_arr[ia]
		var vb := verts_arr[ib]
		var vc := verts_arr[ic]
		# Godot 4 front faces are CW: (vc - va) x (vb - va) points outward with magnitude 2*area.
		var face_n := (vc-va).cross(vb-va)
		var face_sq := face_n.length_squared()
		if face_sq<1.e-24:
			continue
		if face_n.dot(norms_arr[ia]+norms_arr[ib]+norms_arr[ic])<0.0:
			face_n = -face_n
		for vi: int in [ia,ib,ic]:
			var key := _pos_key(verts_arr[vi])
			if not primary.has(key):
				primary[key] = face_n
			else:
				var cur: Vector3 = primary[key]
				var d := face_n.dot(cur)
				# Separate opposing zero-thickness back-to-back shells (>148 deg) from bevels.
				if d<0.0 and d*d>0.7225*face_sq*cur.length_squared():
					var prev_sec: Vector3 = secondary.get(key,Vector3.ZERO)
					secondary[key] = prev_sec+face_n
				else:
					primary[key] = cur+face_n

func _commit_mesh(mesh: ArrayMesh,staged: Array[Dictionary]) -> void:
	var global_primary := {}
	var global_secondary := {}
	for entry in staged:
		var label: String = entry["label"]
		if not _is_global_weld_surface(label): continue
		var arrays: Array = entry["arrays"]
		_accumulate_surface_normals(arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_NORMAL],arrays[Mesh.ARRAY_INDEX],global_primary,global_secondary)
	for entry in staged:
		var label: String = entry["label"]
		var arrays: Array = entry["arrays"]
		var verts_arr: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms_arr: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tans_arr: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var idx_arr: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var primary := global_primary
		var secondary := global_secondary
		if not _is_global_weld_surface(label):
			primary = {}
			secondary = {}
			_accumulate_surface_normals(verts_arr,norms_arr,idx_arr,primary,secondary)
		var v_count := verts_arr.size()
		var custom0 := PackedByteArray()
		custom0.resize(v_count*4)
		for i in v_count:
			var n := norms_arr[i]
			n = n.normalized() if n.length_squared()>1.e-12 else Vector3.UP
			var t := Vector3(tans_arr[4*i],tans_arr[4*i+1],tans_arr[4*i+2])
			var hand := -1.0 if tans_arr[4*i+3]<0.0 else 1.0
			# Godot 4 spatial vertex shader BINORMAL = normalize(cross(NORMAL, TANGENT) * tangent.w).
			var b := n.cross(t)*hand
			if b.length_squared()>1.e-12: b = b.normalized()
			var key := _pos_key(verts_arr[i])
			var s1: Vector3 = primary.get(key,Vector3.ZERO)
			var sn := s1
			if secondary.has(key):
				var s2: Vector3 = secondary[key]
				var u1 := s1.normalized() if s1.length_squared()>1.e-24 else Vector3.ZERO
				var u2 := s2.normalized() if s2.length_squared()>1.e-24 else Vector3.ZERO
				sn = u2 if u2.dot(n)>u1.dot(n) else u1
			elif sn.length_squared()>1.e-24:
				sn = sn.normalized()
			if sn.length_squared()<0.5 or sn.dot(n)<-0.5:
				sn = n
			var n_ts := Vector3(sn.dot(t),sn.dot(b),sn.dot(n))
			n_ts = n_ts.normalized() if n_ts.length_squared()>1.e-12 else Vector3(0.0,0.0,1.0)
			custom0[4*i] = clampi(roundi((n_ts.x*0.5+0.5)*255.0),0,255)
			custom0[4*i+1] = clampi(roundi((n_ts.y*0.5+0.5)*255.0),0,255)
			custom0[4*i+2] = clampi(roundi((n_ts.z*0.5+0.5)*255.0),0,255)
			custom0[4*i+3] = 255
		arrays[Mesh.ARRAY_CUSTOM0] = custom0
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},SURFACE_FLAGS)
		mesh.surface_set_name(mesh.get_surface_count()-1,label)

func _stage(target: Array[Dictionary],idx: PackedInt32Array,label: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts.duplicate()
	arrays[Mesh.ARRAY_NORMAL] = normals.duplicate()
	arrays[Mesh.ARRAY_TEX_UV] = uvs.duplicate()
	arrays[Mesh.ARRAY_TEX_UV2] = back_uvs.duplicate()
	if colors.size(): arrays[Mesh.ARRAY_COLOR] = colors.duplicate()
	if tangents.size(): arrays[Mesh.ARRAY_TANGENT] = tangents.duplicate()
	arrays[Mesh.ARRAY_BONES] = joints.duplicate()
	arrays[Mesh.ARRAY_WEIGHTS] = weights.duplicate()
	arrays[Mesh.ARRAY_INDEX] = idx.duplicate()
	var masks := PackedFloat32Array()
	masks.resize(verts.size()*4)
	for i in verts.size():
		var p := verts[i]
		var w := 0.0
		var loose := 0.0
		for t in 4:
			var bone := joints[i*4+t]
			if bone<15 or bone>=layout.names.size()-8: continue
			var line := layout.names[bone]
			if line.begins_with("Panel") and line.ends_with("_0"): continue
			if (line.begins_with("Cloak_0_") or line.begins_with("LeafCape_0_")): continue
			loose += weights[4*i+t]
			if line.begins_with("Front") or line.begins_with("Back") or line.begins_with("Rear") or line.begins_with("Panel"):
				w += weights[4*i+t]
		if eyelids.size():
			masks[4*i] = eyelids[i].x
			masks[4*i+1] = eyelids[i].y
			masks[4*i+2] = eyelids[i].z
			masks[4*i+3] = 1.0
			continue
		var blink := 0.0
		var eye := Vector2(0.037,1.349)
		if label in ["Keqing0","Keqing1","Keqing2","Keqing3","Keqing4","Keqing5"] and p.z>0.065:
			var xy := Vector2(absf(p.x),p.y)-eye
			var mask := (1.0-smoothstep(0.030,0.046,absf(xy.x)))*(1.0-smoothstep(0.025,0.047,absf(xy.y)))
			# Don't collapse the bridge of the nose as the eyelids meet.
			if label in ["Keqing0","Keqing1"]:
				mask *= smoothstep(0.006,0.021,absf(p.x))
			blink = (-xy.y-0.007+4.6*xy.x*xy.x)*mask
			if label=="Keqing4":
				var arch := 1.362-14.0*(absf(p.x)-0.043)**2
				blink = 1.343+0.48*(p.y-arch)+3.4*(absf(p.x)-0.041)**2-p.y
			elif label=="Keqing5": blink = -0.013
		var iris := tailor!=null and label=="Keqing3"
		if blink!=0.0 or iris:
			masks[4*i+1] = blink
			masks[4*i+2] = 0.009 if label in ["Keqing4","Keqing5"] else 0.0
			masks[4*i+3] = 2.0 if iris else 1.0
			continue
		# X: long hair, streamers and mantles. Exclude the fixed root seam.
		masks[4*i] = smoothstep(0.14,0.92,loose-w)
		masks[4*i+1] = clampf(1.9*w,0,1)
		masks[4*i+2] = clampf(1.8*loose,0,1)
		# The crown and high ponytail have a rigid pin above the first
		# swinging bone. Allow hair volume to fold at floor contact too.
		if label=="Atelier0" and p.y>1.395 and p.z< -0.052:
			masks[4*i+2] = 1.0
	arrays[Mesh.ARRAY_CUSTOM1] = masks
	target.append({"label":label,"arrays":arrays})

# Opaque athletic layer under the split panels for rolls and vaults.
func _liner() -> void:
	verts.clear()
	normals.clear()
	uvs.clear()
	back_uvs.clear()
	eyelids.clear()
	joints.clear()
	weights.clear()
	tangents.clear()
	colors.clear()
	var idx := PackedInt32Array()
	var count := 32
	var fabric := Color("244e43")
	var border := Color("b49355")
	for side in 2:
		var s := 1.0 if side==0 else -1.0
		var hip := layout.pivots[3+side*6]
		var calf := layout.pivots[4+side*6]
		var base := verts.size()
		for band in 9:
			var t: float = [-0.176,-0.10,0,0.11,0.21,0.30,0.36,0.38,0.396][band]
			var width: float = [1.06,1.13,1.14,1.09,1.00,0.91,0.90,0.90,0.91][band]
			var radius := 0.067*width
			var center := hip.lerp(calf,t)
			center.x -= s*(1.0-smoothstep(-0.09,0.14,t))*0.013
			for j in count:
				var angle := TAU*j/count
				var n := Vector3(cos(angle),0,sin(angle))
				var point := center+n*Vector3(radius,0,radius*1.12)
				verts.append(point)
				normals.append(n)
				uvs.append(Vector2(float(j)/count,t))
				back_uvs.append(uvs[-1])
				var tint := border if band==7 else fabric
				colors.append(tint.srgb_to_linear()*(0.85+0.15*cos(angle)))
				joints.append_array(PackedInt32Array([0,3+side*6,0,0]))
				var w := smoothstep(-0.11,0.24,t)
				weights.append_array(PackedFloat32Array([1-w,w,0,0]))
				if band>0:
					var l := base+(band-1)*count+j
					var r := base+(band-1)*count+(j+1)%count
					idx.append_array(PackedInt32Array([l,r,l+count,l+count,r,r+count]))
	_ensure_tangents()
	_stage(_native_surfaces,idx,"AthleticLayer")
	_stage(_fine_surfaces,idx,"AthleticLayer")
