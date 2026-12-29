extends RefCounted

# Replay the shipping shader include in Vulkan. The test supplies CPU-skinned
# sample points and the instance constants for the exact corresponding frame.
# This measures the garment function, not screen pixels or triangle crossings.
const GROUP := 64
const CHUNK := 32
var device: RenderingDevice
var shader: RID
var pipeline: RID
var names := PackedStringArray()
var values := PackedFloat32Array()
var batch := 0
const COUNTERS := 24
const MAXIMA := [7,11,15,19,20]
var totals := PackedInt64Array()

func start() -> bool:
	totals.resize(COUNTERS)
	device = RenderingServer.create_local_rendering_device()
	if not device: return false
	var declarations := ""
	var code := ""
	for line in FileAccess.get_file_as_string("res://shaders/garment_fit.gdshaderinc").split("\n"):
		if line.begins_with("instance uniform"):
			var label := line.get_slice(" ",3)
			var swizzle := ".xyz" if line.contains("vec3 ") else ""
			declarations += "#define %s (data[base+%du]%s)\n"%[label,names.size(),swizzle]
			names.append(label)
		elif line.begins_with("uniform vec4 wall_limits"):
			declarations += "#define WALL_START %du\n"%names.size()
			code += "vec4 wall_limits[8];\n"
		else: code += line+"\n"
	var source := RDShaderSource.new()
	source.source_compute = """#version 450
layout(local_size_x=64) in;
layout(set=0,binding=0,std430) readonly buffer Samples { vec4 data[]; };
layout(set=0,binding=1,std430) buffer Counts { uint stats[]; };
uint base;
"""+declarations+code+"""
float depth(vec3 p,vec3 a,vec3 b,float r) {
	vec3 d=b-a;
	float t=clamp(dot(p-a,d)/max(dot(d,d),1.e-6),0.,1.);
	return r*(1.-.26*t)-length(p-a-d*t);
}
float body_depth(vec3 p) {
	return max(max(depth(p,outfit_left.xyz,outfit_knee_l.xyz,outfit_left.w),
		depth(p,outfit_right.xyz,outfit_knee_r.xyz,outfit_left.w)),
		max(depth(p,outfit_knee_l.xyz,ankle_a.xyz,ankle_a.w),
		depth(p,outfit_knee_r.xyz,ankle_b.xyz,ankle_b.w)));
}
float upper_depth(vec3 p) {
	vec3 hip=(outfit_left.xyz+outfit_right.xyz)*.5;
	float spine=depth(p,hip,spine_end.xyz,spine_end.w);
	float upper=max(depth(p,shoulder_a.xyz,elbow_a.xyz,shoulder_a.w),
		depth(p,shoulder_b.xyz,elbow_b.xyz,shoulder_b.w));
	float lower=max(depth(p,elbow_a.xyz,wrist_a.xyz,elbow_a.w),
		depth(p,elbow_b.xyz,wrist_b.xyz,elbow_b.w));
	return max(spine,max(upper,lower));
}
float wall_depth(vec3 p) {
	// Use the actual physics boxes, not the shader's planes. This catches
	// an incorrectly rotated or clipped plane even if its own test passes.
	float inside = 0.;
	uint off=base+WALL_START+8u;
	vec4 axis=data[off];
	p.xz=vec2(dot(p.xz,axis.xy),dot(p.xz,vec2(-axis.y,axis.x)));
	for (uint i=0u; i<uint(axis.z); i++) {
		vec3 lo=data[off+1u+i*2u].xyz, hi=data[off+2u+i*2u].xyz;
		vec3 depth=min(p-lo,hi-p);
		inside=max(inside,min(depth.x,min(depth.y,depth.z)));
	}
	return inside;
}
void main() {
	uint j = gl_GlobalInvocationID.x*2u;
	// First point always belongs to the first header, following all point pairs.
	if (j>=uint(data[0].w)) return;
	vec4 point = data[j];
	base = uint(point.w);
	vec4 mask = data[j+1u];
	for (uint i=0u; i<8u; ++i) wall_limits[i]=data[base+WALL_START+i];
	vec3 actual = fit_costume(point.xyz,mask);
	// Explicit negative-control probes should stay in place.
	if (mask.z>1.5 && distance(point.xyz,actual)>.0001) atomicAdd(stats[21],1u);
	if (wall_limits[0].w>.5) {
		// Re-run this exact input with only the wall contacts disabled.
		float kind=wall_limits[0].w;
		wall_limits[0].w=0.;
		vec3 uncaught=fit_costume(point.xyz,mask);
		wall_limits[0].w=kind;
		float before=wall_depth(uncaught), after=wall_depth(actual);
		atomicAdd(stats[16],1u);
		if (before>.001) atomicAdd(stats[17],1u);
		if (after>.001 && atomicAdd(stats[18],1u)==0u) {
			stats[22]=j;
			stats[23]=base;
		}
		atomicMax(stats[19],uint(before*10000.));
		atomicMax(stats[20],uint(after*10000.));
	}
	atomicAdd(stats[0],1u);
	if (isnan(actual.x)||isnan(actual.y)||isnan(actual.z)||any(isinf(actual))) atomicAdd(stats[1],1u);
	if (dot(point.xyz,floor_axis)<outfit_right.w-.0001) atomicAdd(stats[2],1u);
	if (dot(actual,floor_axis)<outfit_right.w-.0001) atomicAdd(stats[3],1u);
	if (max(mask.x,mask.y)>.99) {
		atomicAdd(stats[4],1u);
		if (body_depth(point.xyz)>.005) atomicAdd(stats[5],1u);
		if (body_depth(actual)>.005) atomicAdd(stats[6],1u);
		atomicMax(stats[7],uint(max(0.,body_depth(actual))*10000.));
		float start=depth(point.xyz,wrist_b.xyz,weapon_tip.xyz,weapon_tip.w);
		float end=depth(actual,wrist_b.xyz,weapon_tip.xyz,weapon_tip.w);
		atomicAdd(stats[8],1u);
		if (start>.005) atomicAdd(stats[9],1u);
		if (end>.005) atomicAdd(stats[10],1u);
		atomicMax(stats[11],uint(max(0.,end)*10000.));
	}
	if (mask.x>.99) {
		atomicAdd(stats[12],1u);
		if (upper_depth(point.xyz)>.005) atomicAdd(stats[13],1u);
		if (upper_depth(actual)>.005) atomicAdd(stats[14],1u);
		atomicMax(stats[15],uint(max(0.,upper_depth(actual))*10000.));
	}
}
"""
	# One thread per point, not per frame header. Store a record index in
	# the fourth position component (an exactly representable small integer).
	var binary := device.shader_compile_spirv_from_source(source)
	if binary.compile_error_compute!="":
		push_error(binary.compile_error_compute)
		device.free()
		return false
	shader = device.shader_create_from_spirv(binary)
	if shader.is_valid():
		pipeline = device.compute_pipeline_create(shader)
		if pipeline.is_valid(): return true
		device.free_rid(shader)
	device.free()
	return false

var headers := PackedFloat32Array()
var start_index := 0

func frame(actor: Node3D) -> void:
	if batch==CHUNK: flush()
	start_index = headers.size()/4
	for key in names:
		var v = actor.model.get_instance_shader_parameter(key)
		headers.append(v.x)
		headers.append(v.y)
		headers.append(v.z)
		headers.append(v.w if v is Vector4 else 0.0)
	for f: Vector4 in actor.obstacles.limits:
		headers.append(f.x)
		headers.append(f.y)
		headers.append(f.z)
		headers.append(f.w)
	var pose: Transform3D = actor.obstacles.render_pose
	var x := pose.basis.transposed().x
	var boxes: Array[AABB] = actor.obstacles.render_boxes
	headers.append_array(PackedFloat32Array([x.x,x.z,boxes.size(),0.]))
	for box in boxes:
		var lo := box.position-pose.origin
		var hi := box.end-pose.origin
		headers.append_array(PackedFloat32Array([lo.x,lo.y,lo.z,0.,hi.x,hi.y,hi.z,0.]))
	batch += 1

func sample(p: Vector3,m: Vector4) -> void:
	values.append(p.x)
	values.append(p.y)
	values.append(p.z)
	values.append(start_index)
	values.append(m.x)
	values.append(m.y)
	values.append(m.z)
	values.append(m.w)

func flush() -> void:
	if values.is_empty():
		batch = 0
		headers.clear()
		return
	var count := values.size()/8
	var skip := int(values[3])
	for i in count: values[8*i+3] += count*2-skip
	if skip>0: headers = headers.slice(skip*4)
	values.append_array(headers)
	var bindings: Array[RDUniform] = []
	var buffers: Array[RID] = []
	var empty := PackedInt32Array()
	empty.resize(COUNTERS)
	for data: PackedByteArray in [values.to_byte_array(),empty.to_byte_array()]:
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		uniform.binding = buffers.size()
		var buffer := device.storage_buffer_create(data.size(),data)
		uniform.add_id(buffer)
		buffers.append(buffer)
		bindings.append(uniform)
	var descriptor := device.uniform_set_create(bindings,shader,0)
	var task := device.compute_list_begin()
	device.compute_list_bind_compute_pipeline(task,pipeline)
	device.compute_list_bind_uniform_set(task,descriptor,0)
	device.compute_list_dispatch(task,ceili(count/float(GROUP)),1,1)
	device.compute_list_end()
	device.submit()
	device.sync()
	var counts := device.buffer_get_data(buffers[1]).to_int32_array()
	if counts[18]:
		var sample_offset := counts[22]*4
		var header := (counts[23]+names.size())*4
		print("First wall miss ",values.slice(sample_offset,sample_offset+8),
			" faces ",values.slice(header,header+32)," actor and boxes ",
			values.slice(header+32,header+36+int(values[header+34])*8))
	for i in COUNTERS:
		totals[i] = maxi(totals[i],counts[i]) if i in MAXIMA else totals[i]+counts[i]
	device.free_rid(descriptor)
	for buf in buffers: device.free_rid(buf)
	batch = 0
	headers.clear()
	values.clear()

func finish() -> bool:
	flush()
	device.free_rid(pipeline)
	device.free_rid(shader)
	device.free()
	print("Vulkan samples ",totals[0]," invalid ",totals[1]," floor ",totals[2]," -> ",totals[3],
		" leg tests ",totals[4]," >5mm ",totals[5]," -> ",totals[6]," max mm ",totals[7]*0.1)
	for i in [8,12]:
		print("Vulkan ", "weapon" if i==8 else "upper", " ",totals[i]," >5mm ",totals[i+1]," -> ",totals[i+2]," max mm ",snappedf(totals[i+3]*.1,.1))
	if totals[16]:
		print("Vulkan wall tests ",totals[16]," >1mm ",totals[17]," -> ",totals[18],
			" max mm ",snappedf(totals[19]*.1,.1)," -> ",snappedf(totals[20]*.1,.1))
	if totals[21]: push_error("Unwanted wall correction on %d control points"%totals[21])
	return totals[0]>0 and totals[1]==0 and totals[3]==0 and totals[4]>0 and totals[6]==0 and totals[18]==0 and totals[21]==0 \
		and totals[10]==0 and totals[14]==0
