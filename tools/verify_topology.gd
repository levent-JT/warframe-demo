extends SceneTree

# Compare each refined triangle with its corresponding control triangle.
# Weld only positions for the measurement. Attribute indices must remain
# independent on both sides of an authored crease or UV cut.
# Run with --headless --script ../tools/verify_topology.gd. Pass
# -- --scratch to inspect an isolated bake instead of the project meshes.
# Add --tailoring after -- to check the procedural hair and folded panels.
const Roster = preload("res://scripts/characters/roster.gd")
var positions := {}
var midpoints := {}
var cracks := 0
var splits := 0
var worst := 0.
var inverted := 0
var flat := 0
var repeated := 0
var bad_tangent := 0
var failed := false

func _initialize() -> void:
	var folder := "res://assets/models/"
	var ids := Roster.NAMES.keys()
	for arg in OS.get_cmdline_user_args():
		if arg=="--scratch": folder = "res://../tools/godot/localappdata/"
		if arg.begins_with("--only="): ids = Array(arg.trim_prefix("--only=").split(","))
	for id in ids:
		if id not in Roster.NAMES:
			printerr("Unknown avatar ",id)
			quit(1)
			return
		if id=="runner": continue
		var low := load(folder+id+"_play.res") as ArrayMesh
		var high := load(folder+id+"_detail.res") as ArrayMesh
		if not low or not high or low.get_surface_count()==0 or low.get_surface_count()!=high.get_surface_count():
			quit(1)
			return
		positions.clear()
		midpoints.clear()
		inverted = 0
		splits = 0
		cracks = 0
		flat = 0
		worst = 0.
		repeated = 0
		bad_tangent = 0
		for s in low.get_surface_count():
			if low.surface_get_name(s)!=high.surface_get_name(s): failed = true
			if low.surface_get_name(s)=="AthleticLayer": continue
			_inspect(low.surface_get_arrays(s),high.surface_get_arrays(s))
			if low.surface_get_name(s)=="Atelier0" and "--tailoring" in OS.get_cmdline_user_args():
				_tailoring(id,low.surface_get_arrays(s))
		if cracks+inverted+flat+repeated+bad_tangent: failed = true
		print(id," split ",splits," cracks ",cracks," worst um %.3f" % (worst*1e6)," inverted ",inverted," flat ",flat," redundant bones ",repeated," skewed tangents ",bad_tangent)
	quit(int(failed))

func _inspect(source: Array,detail: Array) -> void:
	var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var q: PackedVector3Array = detail[Mesh.ARRAY_VERTEX]
	var tris: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var refined: PackedInt32Array = detail[Mesh.ARRAY_INDEX]
	if refined.size()!=4*tris.size() or q.size()<p.size():
		failed = true
		return
	var ids := PackedInt32Array()
	for point in p:
		if not positions.has(point): positions[point] = positions.size()
		ids.append(positions[point])
	var normals: PackedVector3Array = detail[Mesh.ARRAY_NORMAL]
	var tangent: PackedFloat32Array = detail[Mesh.ARRAY_TANGENT]
	var weights: PackedFloat32Array = detail[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = detail[Mesh.ARRAY_BONES]
	for i in q.size():
		if not q[i].is_finite() or not normals[i].is_finite() or (i<p.size() and q[i]!=p[i]):
			failed = true
		for j in 4:
			var n := i*4+j
			if weights[n]<=0.: continue
			for k in range(i*4,n):
				if weights[k]>0. and bones[k]==bones[n]: repeated += 1
		if i>=p.size() and tangent.size():
			var t := Vector3(tangent[4*i],tangent[4*i+1],tangent[4*i+2])
			if not t.is_finite() or absf(normals[i].dot(t))>.002: bad_tangent += 1
	var seen := {}
	for i in range(0,tris.size(),3):
		var a := p[tris[i]]
		var face := (p[tris[i+1]]-a).cross(p[tris[i+2]]-a)
		if face.length_squared()<1.e-24:
			flat += 1
			continue
		for j in range(i*4,i*4+12,3):
			var v := q[refined[j]]
			if face.dot((q[refined[j+1]]-v).cross(q[refined[j+2]]-v))<=0.: inverted += 1
		for j in 3:
			var middle := refined[i*4+9+j]
			if seen.has(middle): continue
			seen[middle] = true
			var u := ids[tris[i+j]]
			var v := ids[tris[i+(j+1)%3]]
			var edge := Vector2i(mini(u,v),maxi(u,v))
			if midpoints.has(edge):
				splits += 1
				var distance := q[middle].distance_to(midpoints[edge])
				worst = maxf(worst,distance)
				if distance>.000001: cracks += 1
			else:
				midpoints[edge] = q[middle]

# Compare the normal used for shading with the face on the actual cut,
# skipping flat end caps. Count unpaired edge segments at hair roots/tips.
func _tailoring(id: String,source: Array) -> void:
	var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var tris: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var rims := {}
	var angles := [0.,0.]
	var counts := [0,0]
	var skew := [0,0]
	for i in range(0,tris.size(),3):
		var a := tris[i]
		var b := tris[i+1]
		var c := tris[i+2]
		var kind := roundi(uv[a].x)
		if kind not in [1,5,6] and not (kind==0 and id=="qizou" and p[a].y<.95 and p[a].y>.60): continue
		var slot := 0 if kind==1 else 1
		if slot==0:
			for j in 3:
				var x := tris[i+j]
				var y := tris[i+(j+1)%3]
				if uv[x].y==uv[y].y and uv[x].y in [0.,1.]:
					var key := Vector2i(mini(x,y),maxi(x,y))
					rims[key] = rims.get(key,0)+1
		if uv[a].y==uv[b].y and uv[a].y==uv[c].y: continue
		var face := (p[b]-p[a]).cross(p[c]-p[a]).normalized()
		var average := (n[a]+n[b]+n[c]).normalized()
		var angle := rad_to_deg(acos(minf(1.,absf(average.dot(face)))))
		angles[slot] += angle
		counts[slot] += 1
		if angle>25.: skew[slot] += 1
	# The lower edge of each scalp lining is an intentionally open
	# circle with 64 segments. Swept locks must not add any openings.
	var open_edges := rims.values().count(1)
	if open_edges>64:
		failed = true
		push_error(id+" has open hair tips or roots")
	if not counts[0] or not counts[1]:
		failed = true
		push_error(id+" is missing hair or cloth geometry")
		return
	print(id," hair end edges ",open_edges," mean normal error deg (hair, panels) %.2f %.2f" %
		[angles[0]/counts[0],angles[1]/counts[1]]," >25 deg ",skew)
