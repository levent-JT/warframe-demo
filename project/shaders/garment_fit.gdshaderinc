// In actor space, after GPU skinning. Defaults disable this for the
// untouched practice targets. All passes share the same uniform slots.
instance uniform vec4 outfit_left : instance_index(0);
instance uniform vec4 outfit_right : instance_index(1);
instance uniform vec4 outfit_knee_l : instance_index(2);
instance uniform vec4 outfit_knee_r : instance_index(3);
instance uniform vec4 outfit_lids : instance_index(4);

instance uniform vec4 ankle_a : instance_index(5);
instance uniform vec4 ankle_b : instance_index(6);
instance uniform vec4 spine_end : instance_index(7);
instance uniform vec4 shoulder_a : instance_index(8);
instance uniform vec4 shoulder_b : instance_index(9);
instance uniform vec4 elbow_a : instance_index(10);
instance uniform vec4 elbow_b : instance_index(11);
instance uniform vec4 wrist_a : instance_index(12);
instance uniform vec4 wrist_b : instance_index(13);
instance uniform vec3 floor_axis : instance_index(14);

instance uniform vec4 weapon_tip : instance_index(15);

// Pairs of (horizontal normal, distance, type) and finite extents in
// tangent/height coordinates. Shared by the surface and silhouette passes.
uniform vec4 wall_limits[8];
// High-frequency GPU silk & hair-tip aerodynamic micro-flutter (xy=local flow XZ, z=amp, w=phase).
// Evaluated identically across Main, Outline & Rim passes BEFORE collision fit (zero outline gap or clipping!).
global uniform vec4 cloth_flutter;
// Negative amplitude reserves the global input for standalone contact probes.
uniform vec4 actor_flutter = vec4(0.0, 0.0, -1.0, 0.0);

vec3 fit_walls(vec3 q) {
	for (int i=0; i<8; i+=2) {
		vec4 face = wall_limits[i];
		if (face.w<.5) break;
		float depth = dot(q.xz,face.xy)-face.z+.012;
		if (depth<=0.) continue;
		vec4 span = wall_limits[i+1];
		vec2 uv = vec2(dot(q.xz,vec2(-face.y,face.x)),q.y);
		float over = uv.y-clamp(uv.y,span.z,span.w);
		if (face.w>1.5) {
			// Moving toward the actor exits the box at the first of
			// its two visible faces. Keep a small radius at the corner.
			float side = uv.x-clamp(uv.x,-.012,.012);
			depth += min(side*span.x,side*span.y);
		} else {
			float edge = uv.x-clamp(uv.x,span.x,span.y);
			depth -= 36.*edge*edge;
		}
		// Round over the sill rather than snapping when a tassel moves
		// above it. The inset is a distance, independent of iteration count.
		depth -= 36.*over*over;
		if (depth<=0.) continue;
		q.xz -= face.xy*depth;
		// Lifting along a slope's own normal can push the point straight
		// back into the wall. Include partially weighted seams as well.
		q.y += max(0.,outfit_right.w+.013-dot(q,floor_axis))/max(.5,floor_axis.y);
	}
	return q;
}

vec3 fit_panel(vec3 p, vec3 start, vec3 end, float r) {
	vec3 axis = end - start;
	float t = clamp(dot(p - start, axis) / max(dot(axis, axis), 1e-6), 0., 1.);
	vec3 radial = p - (start + t * axis);
	float dist = length(radial);
	float clearance = r * (1.0 - 0.26 * t);
	return p + radial * (max(0.0, clearance - dist) / max(0.001, dist));
}

// A normal push may tunnel through the plane on a slide. Resolve the
// intersection with the horizontal cross-section of the capsule instead.
vec3 constrained_push(vec3 p, vec3 a, vec3 b, float r) {
	vec3 ab = b-a;
	float t = clamp(dot(p-a,ab)/max(dot(ab,ab),1.e-6),0.,1.);
	vec3 d = p-a-t*ab;
	float radius = r*(1.-.26*t);
	if (dot(d,d)>=radius*radius) return p;
	float offset = dot(d,floor_axis);
	float dist = length(d);
	float push = (radius+.0008-dist)/max(dist,.00001);
	if (dist>.0001 && dot(p,floor_axis)+offset*push>=outfit_right.w+.013) {
		return p+d*push;
	}
	vec3 lateral = d-offset*floor_axis;
	float side = length(lateral);
	float delta = sqrt(max(0.,radius*radius-offset*offset));
	if (side < .0001) lateral = cross(floor_axis,abs(floor_axis.x)<.9 ? vec3(1.,0.,0.) : vec3(0.,0.,1.));
	return p+normalize(lateral)*(delta-side+.0008);
}

vec3 fit_costume(vec3 p, vec4 mask) {
	if (outfit_left.w <= 0.0) { return p; }
	if (mask.w > 0.5) {
		vec3 d = mask.xyz * outfit_knee_l.w;
		if (mask.w>1.5) d.x += outfit_knee_r.w * (1.-smoothstep(.0,.66,outfit_knee_l.w));
		vec3 u = 2.0 * cross(outfit_lids.xyz, d);
		return p + d + outfit_lids.w * u + cross(outfit_lids.xyz, u);
	}
	if (mask.z < 0.001) { return p; }
	vec3 q = p;
	vec4 flutter = actor_flutter.z >= 0.0 ? actor_flutter : cloth_flutter;
	if (flutter.z > 0.001) {
		float tip = mask.z * mask.z;
		float wave_pos = dot(p.xz, flutter.xy) * 14.0 - p.y * 12.0;
		float w1 = sin(flutter.w * 2.3 - wave_pos + p.x * 8.5);
		float w2 = cos(flutter.w * 3.9 - wave_pos * 1.45 - p.z * 10.5);
		float amp = (mask.x > 0.001 ? 0.0095 : 0.0075) * flutter.z * tip;
		vec3 side_ax = vec3(-flutter.y, 0.0, flutter.x);
		q += (side_ax * (w1 * 0.72 + w2 * 0.34) + vec3(0.0, w2 * 0.40, 0.0) + vec3(flutter.x, 0.0, flutter.y) * (w1 * 0.26)) * amp;
	}
	vec3 base_q = q;
	if (mask.x > 0.001) {
		// Long strands also meet the torso and arms when they swing in.
		vec3 hip = (outfit_left.xyz + outfit_right.xyz)*.5;
		q = fit_panel(q, hip, spine_end.xyz, spine_end.w);
		q = fit_panel(q, shoulder_a.xyz, elbow_a.xyz, shoulder_a.w);
		q = fit_panel(q, shoulder_b.xyz, elbow_b.xyz, shoulder_b.w);
		q = fit_panel(q, elbow_a.xyz, wrist_a.xyz, elbow_a.w);
		q = fit_panel(q, elbow_b.xyz, wrist_b.xyz, elbow_b.w);
		q = mix(base_q,q,mask.x);
	}
	float strength = max(mask.x,mask.y);
	vec3 cloth = q;
	q = fit_panel(q, wrist_b.xyz, weapon_tip.xyz, weapon_tip.w);
	q = fit_panel(q, outfit_knee_l.xyz, ankle_a.xyz, ankle_a.w);
	q = fit_panel(q, outfit_knee_r.xyz, ankle_b.xyz, ankle_b.w);
	q = fit_panel(q, outfit_left.xyz, outfit_knee_l.xyz, outfit_left.w);
	q = fit_panel(q, outfit_right.xyz, outfit_knee_r.xyz, outfit_left.w);
	q = mix(cloth,q,strength);
	// Spread along the support plane. Re-project after the tangential
	// shift, so an uphill slide never drives the hem into the ramp.
	float drag = max(0.0, 0.014 + outfit_right.w - dot(q,floor_axis));
	vec3 tangent = vec3(0.,0.,1.) - floor_axis.z*floor_axis;
	q += drag*(floor_axis + tangent*.64);
	bool near_wall = wall_limits[0].w>.5;
	if (near_wall) q = fit_walls(q);
	// If two constraints overlap, moving a point out of the second may
	// put it back inside the first. Revisit only the displaced vertices.
	if (strength>.98 && (drag>0. || distance(q,base_q)>.0002 || distance(q,cloth)>.0002)) {
		vec3 pelvis = (outfit_left.xyz + outfit_right.xyz)*.5;
		// Ordinary contacts settle in one or two passes. Inside a
		// narrow gap, use the net correction as a sliding direction.
		for (int i=0; i<28; i++) {
			vec3 previous = q;
			float pressure2 = 0.;
			// Revisit all active contacts together. The barrel can pin a
			// streamer to a forearm while the upper arm crosses the torso.
			if (mask.x>.98) {
				vec3 r0 = q;
				q = constrained_push(q,pelvis,spine_end.xyz,spine_end.w);
				pressure2 = max(pressure2,dot(q-r0,q-r0)); r0 = q;
				q = constrained_push(q,shoulder_a.xyz,elbow_a.xyz,shoulder_a.w);
				pressure2 = max(pressure2,dot(q-r0,q-r0)); r0 = q;
				q = constrained_push(q,shoulder_b.xyz,elbow_b.xyz,shoulder_b.w);
				pressure2 = max(pressure2,dot(q-r0,q-r0)); r0 = q;
				q = constrained_push(q,elbow_a.xyz,wrist_a.xyz,elbow_a.w);
				pressure2 = max(pressure2,dot(q-r0,q-r0)); r0 = q;
				q = constrained_push(q,elbow_b.xyz,wrist_b.xyz,elbow_b.w);
				pressure2 = max(pressure2,dot(q-r0,q-r0));
			}
			vec3 r1 = q;
			q = constrained_push(q,wrist_b.xyz,weapon_tip.xyz,weapon_tip.w);
			pressure2 = max(pressure2,dot(q-r1,q-r1)); r1 = q;
			q = constrained_push(q,outfit_knee_l.xyz,ankle_a.xyz,ankle_a.w);
			q = constrained_push(q,outfit_knee_r.xyz,ankle_b.xyz,ankle_b.w);
			q = constrained_push(q,outfit_left.xyz,outfit_knee_l.xyz,outfit_left.w);
			q = constrained_push(q,outfit_right.xyz,outfit_knee_r.xyz,outfit_left.w);
			pressure2 = max(pressure2,dot(q-r1,q-r1));
			if (near_wall) {
				pressure2 = max(pressure2,dot(q-previous,q-previous));
				q = fit_walls(q);
			}
			vec3 step_delta = q-previous;
			float travel2 = dot(step_delta,step_delta);
			if (travel2<1.e-9 && pressure2<1.e-6) break;
			if (travel2<1.e-9 && i<26) {
				q += vec3(q.x>=0. ? 0.006 : -0.006, 0.004, -0.004);
				q += floor_axis*max(0.,outfit_right.w+.013-dot(q,floor_axis));
				continue;
			}
			if (i>=3 && i<26) {
				// In a pinched fold two large corrections almost cancel.
				// Accelerate only their small remaining tangent, by at most
				// four millimetres. The final two passes stay unaccelerated.
				float squeeze = max(0.,sqrt(pressure2)-sqrt(travel2)-.001);
				float glide = min(.004,.42*squeeze)/sqrt(travel2+1.e-8);
				q += (.75+glide)*step_delta;
				q += floor_axis*max(0.,outfit_right.w+.013-dot(q,floor_axis));
			}
		}
	}
	return q;
}
