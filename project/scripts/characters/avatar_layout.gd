extends RefCounted

# Source coordinates are in metres, with +Z forward and left on +X.
# Each row is the rest pivot of a separately skinned link. No scene nodes
# from the practice targets or their animation code are used at runtime.
# Uniform correction of the imported meshes, measured at the face in idle.
# Keep limb ratios intact. Never read these values when resolving a hit.
const MODEL_FIT := {
	"furina": 1.055, "hutao": 1.05, "aha": 1.04, "firefly": 1.04,
	"raiden": 1.09, "kafka": 1.125, "acheron": 1.10,
}
const TURN := Basis(Vector3.UP,PI)
const HAIR := 0
const MANTLE := 1
const SASH := 2
const HEM := 3
const FRINGE := 4
var small: bool
var wide_drape := false
var scale: float
var head_scale := 1.0
var pivots: Array[Vector3] = []
var names: Array[String] = []
var chains: Array[Dictionary] = []
var xpbd_strands: Array[Dictionary] = []
var xpbd_sheets: Array[Dictionary] = []
var slots := {}
var bindings := {}
var rest_axis: Array[Basis] = []
var lengths := Vector3.ZERO
var arm_scale: float
var arm_lengths: Vector2
const COLUMNS := 16
const ROWS := 4
const RISE := 0.126
const WAIST := 0.951
var grid := -1
var panel_top := WAIST
var panel_bottom := WAIST-RISE*(ROWS-1)
var panel_center_z := 0.030

func _init(id: String) -> void:
	const Official = preload("res://scripts/characters/layouts/official_layout.gd")
	var is_official := Official.has_profile(id)
	small = id=="nahida"
	var is_aha := id=="aha"
	wide_drape = is_aha
	scale = float(Official.get_profile(id).scale) if is_official else (1.19 if small else (1.0 if is_aha else 1.15))
	scale *= float(MODEL_FIT.get(id, 1.0))
	if is_official:
		pivots.assign(Official.get_profile(id).core)
	elif is_aha:
		pivots.assign([Vector3(0,0.9860,0.0284),Vector3(0,1.1438,0.0346),Vector3(0,1.4057,-0.0071)])
	elif small:
		pivots.assign([Vector3(0,0.659,0.015),Vector3(0,0.785,0.037),Vector3(0,1.043,0.010)])
	else:
		pivots.assign([Vector3(0,0.826,0.032),Vector3(0,0.977,0.032),Vector3(0,1.267,0.019)])
	names.assign(["Hip","Chest","Head"])
	for side in 2:
		var s := 1.0-side*2.0
		var row: Array
		if is_official:
			row = Official.get_profile(id).limb
		elif is_aha:
			row = [Vector3(0.0684,0.9860,0.0284),Vector3(0.0684,0.5476,0.0081),Vector3(0.0686,0.1399,-0.0272),
				Vector3(0.0986,1.3228,-0.0105),Vector3(0.2681,1.1824,-0.0179),Vector3(0.4307,1.0680,-0.0141)]
		elif small:
			row = [Vector3(0.058,0.658,0.019),Vector3(0.045,0.342,0.010),Vector3(0.033,0.075,-0.002),
				Vector3(0.073,0.943,-0.003),Vector3(0.168,0.802,-0.002),Vector3(0.241,0.688,-0.002)]
		else:
			row = [Vector3(0.070,0.826,0.032),Vector3(0.060,0.455,0.027),Vector3(0.049,0.094,0.000),
				Vector3(0.122,1.159,-0.008),Vector3(0.250,1.011,-0.006),Vector3(0.362,0.902,-0.004)]
		for p: Vector3 in row:
			pivots.append(p*Vector3(s,1,1))
		for limb in ["Thigh","Calf","Foot","UpperArm","Forearm","Hand"]:
			names.append(("L " if side==0 else "R ")+limb)
	for i in 15:
		var axis := Basis.IDENTITY
		if i in [3,4,6,7,9,10,12,13]:
			var down := TURN*pivots[i].direction_to(pivots[i+1])
			axis = Basis(Quaternion(down,Vector3.DOWN))
		if i in [8,14]:
			var fingers := Vector3(0.54 if small else (0.79 if (is_aha or is_official) else 0.78),-0.83 if small else (-0.61 if (is_aha or is_official) else -0.62),0)
			fingers.x *= -1.0 if i==8 else 1.0
			axis = Basis.looking_at(fingers.normalized(),Vector3.FORWARD).inverse()
		rest_axis.append(axis*TURN)
	lengths = Vector3(pivots[3].distance_to(pivots[4]),pivots[4].distance_to(pivots[5]),pivots[5].y)*scale
	arm_lengths = Vector2(pivots[6].distance_to(pivots[7]), pivots[7].distance_to(pivots[8])) * scale
	arm_scale = (arm_lengths.x + arm_lengths.y) / 0.599
	if is_official:
		Official.populate(self,id)
	elif small:
		preload("res://scripts/characters/layouts/nahida_layout.gd").populate(self,id)
	elif is_aha:
		preload("res://scripts/characters/layouts/aha_layout.gd").populate(self,id)
	elif id=="keqing":
		preload("res://scripts/characters/layouts/keqing_layout.gd").populate(self,id)

	# The index finger can rest on the trigger independently of the grip.
	for side in 2:
		var hand := 8+6*side
		var first := Vector3(0,0,-0.048 if small else (-0.062 if (is_aha or is_official) else -0.058))
		for digit in 2:
			for j in 2:
				var offset := first+Vector3(0,(0.019 if digit else -0.011),-j*(0.026 if small else (0.036 if (is_aha or is_official) else 0.033)))
				names.append("Grip%d_%d_%d"%[side,digit,j])
				pivots.append(pivots[hand]+rest_axis[hand].inverse()*offset)

func _chain(id: String, kind: int, parent: int, side: float, points: Array, source: Array=[], drag_mul:=1.0) -> void:
	slots[id] = names.size()
	chains.append({"first":names.size(),"count":points.size(),"kind":kind,"base":parent,"side":side,"drag_mul":drag_mul})
	for j in points.size():
		if j<source.size():
			bindings[source[j]] = names.size()
		names.append(id+str(j))
		pivots.append(points[j]*Vector3(-side if side!=0 else 1.0,1,1))

func _xpbd_strand(id: String, kind: int, parent: int, pin_bone: int, side: float, points: Array, drag_mul:=1.0, hang_angle:=0.0) -> void:
	slots[id] = names.size()
	xpbd_strands.append({"first":names.size(),"count":points.size(),"kind":kind,"base":parent,"pin_bone":pin_bone,"side":side,"drag_mul":drag_mul,"hang_angle":hang_angle})
	for j in points.size():
		names.append(id+str(j))
		pivots.append(points[j])

func _xpbd_sheet(id: String, kind: int, parent: int, pin_bones: Array, cols: int, rows: int, points: Array, drag_mul:=1.0) -> void:
	slots[id] = names.size()
	xpbd_sheets.append({"first":names.size(),"cols":cols,"rows":rows,"kind":kind,"base":parent,"pin_bones":pin_bones,"drag_mul":drag_mul})
	for r in rows:
		for c in cols:
			names.append("%s_%d_%d"%[id,r,c])
			pivots.append(points[r*cols+c])

# Single-source-of-truth rest coordinate projections (supports arbitrary cols x rows sheets!)
func project_sheet_uv(slot_name: String,p: Vector3,use_z:=false) -> Vector2:
	var base: int = slots[slot_name]
	var cols := 2
	var rows := 5
	for sh in xpbd_sheets:
		if int(sh.first)==base:
			cols = int(sh.cols)
			rows = int(sh.rows)
			break
	var c_mid := cols/2
	var fy := 0.0
	if use_z:
		var z_top := pivots[base+c_mid].z
		var z_bot := pivots[base+(rows-1)*cols+c_mid].z
		if p.z>=z_top:
			fy = 0.0
		elif p.z<=z_bot:
			fy = float(rows-1)
		else:
			for r in rows-1:
				var z0 := pivots[base+r*cols+c_mid].z
				var z1 := pivots[base+(r+1)*cols+c_mid].z
				if p.z<=z0 and p.z>=z1:
					fy = float(r)+(z0-p.z)/maxf(0.001,z0-z1)
					break
	else:
		var y_top := pivots[base+c_mid].y
		var y_bot := pivots[base+(rows-1)*cols+c_mid].y
		if p.y>=y_top:
			fy = 0.0
		elif p.y<=y_bot:
			fy = float(rows-1)
		else:
			for r in rows-1:
				var y0 := pivots[base+r*cols+c_mid].y
				var y1 := pivots[base+(r+1)*cols+c_mid].y
				if p.y<=y0 and p.y>=y1:
					fy = float(r)+(y0-p.y)/maxf(0.001,y0-y1)
					break
	var r0 := mini(floori(fy),rows-2)
	var rf := fy-float(r0)
	var fx := 0.0
	if cols==2:
		var x0 := lerpf(pivots[base+r0*2].x,pivots[base+(r0+1)*2].x,rf)
		var x1 := lerpf(pivots[base+r0*2+1].x,pivots[base+(r0+1)*2+1].x,rf)
		fx = clampf((p.x-x0)/maxf(0.02,x1-x0),0.0,1.0)
	else:
		var x_first := lerpf(pivots[base+r0*cols].x,pivots[base+(r0+1)*cols].x,rf)
		var x_last := lerpf(pivots[base+r0*cols+cols-1].x,pivots[base+(r0+1)*cols+cols-1].x,rf)
		if p.x<=x_first:
			fx = 0.0
		elif p.x>=x_last:
			fx = 1.0
		else:
			for c in cols-1:
				var xc0 := lerpf(pivots[base+r0*cols+c].x,pivots[base+(r0+1)*cols+c].x,rf)
				var xc1 := lerpf(pivots[base+r0*cols+c+1].x,pivots[base+(r0+1)*cols+c+1].x,rf)
				if p.x>=xc0 and p.x<=xc1:
					fx = (float(c)+(p.x-xc0)/maxf(0.015,xc1-xc0))/float(cols-1)
					break
	return Vector2(fx,fy)

func project_strand_t(slot_name: String,count: int,p: Vector3) -> float:
	var base: int = slots[slot_name]
	if slot_name.begins_with("CoatSleeve"):
		# A cut normal to the sleeve keeps both edges of the cuff together.
		var nearest := INF
		var u := 0.0
		for j in count-1:
			var start := pivots[base+j]
			var axis := pivots[base+j+1] - start
			var t := clampf((p-start).dot(axis) / axis.length_squared(), 0.0, 1.0)
			var d := p.distance_squared_to(start+axis*t)
			if d < nearest:
				nearest = d
				u = j + t
		return u
	var y_top := pivots[base].y
	if p.y>=y_top:
		return -(p.y-y_top)/0.055
	var y_bot := pivots[base+count-1].y
	if p.y<=y_bot:
		return float(count-1)
	for j in count-1:
		var y0 := pivots[base+j].y
		var y1 := pivots[base+j+1].y
		if p.y<=y0 and p.y>=y1:
			return float(j)+(y0-p.y)/maxf(0.001,y0-y1)
	return float(count-1)

func sample_strand_abs_x(slot_name: String,count: int,u: float) -> float:
	var base: int = slots[slot_name]
	var uc := clampf(u,0.0,float(count-1))
	var s0 := mini(floori(uc),count-2)
	var sf := uc-float(s0)
	return lerpf(absf(pivots[base+s0].x),absf(pivots[base+s0+1].x),sf)

# Per-azimuth hem bottom Y (Nahida's lotus-petal dress is shorter in front & longer in back!)
func panel_bottom_at(angle_rad: float) -> float:
	if not small:
		return panel_bottom
	var ca := cos(angle_rad)
	var front_w := smoothstep(0.10,0.85,ca)
	var back_w := smoothstep(-0.10,-0.85,ca)
	return lerpf(lerpf(0.468,0.548,front_w),0.405,back_w)
