extends RefCounted

# Ambient contact between locks of hair, jewelry and layers of cloth.
# Bake into vertex alpha once, before subdivision. No texture reads,
# camera-space buffers or extra mesh passes are needed during play.
const UNIT := 160.0
const RAYS := 12

static func bake(p: PackedVector3Array,n: PackedVector3Array,indices: PackedInt32Array,colors: PackedColorArray) -> void:
	var box := AABB(p[0],Vector3.ZERO)
	for v in p: box = box.expand(v)
	box = box.grow(0.06)
	var dim := Vector3i((box.size*UNIT).ceil())+Vector3i.ONE
	var step_z := dim.x*dim.y
	var field := PackedByteArray()
	field.resize(step_z*dim.z)
	var pts := PackedVector3Array()
	for v in p: pts.append((v-box.position)*UNIT)
	# Uniformly rasterize the triangles, including the sparse cape panels.
	for i in range(0,indices.size(),3):
		var a := pts[indices[i]]
		var b := pts[indices[i+1]]
		var c := pts[indices[i+2]]
		var h := maxi(1,ceili(maxf(a.distance_to(c),b.distance_to(c))*1.32))
		for j in h+1:
			var t := float(j)/h
			var left := a.lerp(c,t)
			var right := b.lerp(c,t)
			var w := maxi(1,ceili(left.distance_to(right)*1.32))
			for k in w+1:
				var q := Vector3i(left.lerp(right,float(k)/w))
				field[q.x+q.y*dim.x+q.z*step_z] = 1
	var rays := PackedVector3Array()
	for i in RAYS:
		var y := (i+.5)/RAYS
		var r := sqrt(1.0-y*y)
		rays.append(Vector3(cos(i*2.39996)*r,y,sin(i*2.39996)*r))
	var ao := PackedFloat32Array()
	for i in p.size():
		var start := pts[i]+n[i]*0.76
		var frame := Basis(Quaternion(Vector3.UP,n[i])) if n[i].length_squared()>.99 else Basis.IDENTITY
		var total := 0.0
		for axis in rays:
			var dir := frame*axis
			for j in 5:
				var q := Vector3i(start+dir*(1.15+j*1.19))
				if field[q.x+q.y*dim.x+q.z*step_z]:
					total += (1.0-j*0.16)*(.6+.8*axis.y)
					break
		ao.append(clampf(1.0-total/RAYS,0.,1.))
	# Smooth within each piece, never across edges of adjacent garments.
	var sums := PackedFloat32Array()
	var weights := PackedInt32Array()
	sums.resize(p.size())
	weights.resize(p.size())
	for pass_id in 2:
		sums.fill(0.)
		weights.fill(0)
		for j in range(0,indices.size(),3):
			var mean := (ao[indices[j]]+ao[indices[j+1]]+ao[indices[j+2]])/3.0
			for k in 3:
				sums[indices[j+k]] += mean
				weights[indices[j+k]] += 1
		for i in p.size():
			if weights[i]>0: ao[i] = lerpf(ao[i],sums[i]/weights[i],0.76)
	for i in colors.size(): colors[i].a = ao[i]
