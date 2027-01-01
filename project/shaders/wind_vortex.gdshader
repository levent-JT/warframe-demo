shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D gusts : repeat_enable, filter_linear_mipmap;
uniform int layer;
uniform vec2 storm; // age, strength

varying vec4 flow;
varying vec3 tint;
varying float opacity;

// A narrow throat pulls in surface dust and flares into a cloud shelf.
float radius(float h) {
	return 3.8 + 6.5 * exp(-42.0 * h) + 22.0 * h * h * h + 13.0 * smoothstep(0.77, 1.0, h);
}

vec3 channel(float h, float angle, float width) {
	float t = storm.x;
	vec2 axis = vec2(sin(h * 5.0 - t * 0.84), cos(h * 6.0 - t * 0.65));
	axis += 0.38 * vec2(cos(h * 14.0 - t * 1.6), sin(h * 11.0 - t * 1.8));
	axis *= 2.85 * smoothstep(0.0, 0.38, h);
	float ripple = sin(angle * 3.0 - h * 14.0 - t * 1.9);
	float r = (radius(h) * (1.0 + ripple * 0.064) + width) * mix(0.28, 1.0, storm.y);
	vec2 pos = axis + r * vec2(cos(angle), sin(angle));
	return vec3(pos.x, h * 84.0 * mix(0.4, 1.0, storm.y), pos.y);
}

void vertex() {
	float t = storm.x;
	float id = float(INSTANCE_ID) + 0.5;
	vec4 seed = fract(sin(id * vec4(5.93, 9.73, 8.17, 2.51)) * 1684.639);
	tint = vec3(1.0);
	opacity = storm.y;
	flow = vec4(0.0);
	if (layer == 0) {
		float a = UV.x * TAU;
		float h = UV.y;
		VERTEX = channel(h, a, 0.0);
		vec3 eye = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD - VERTEX;
		vec3 view = eye / max(0.001, length(eye));
		float facing = abs(dot(view.xz, vec2(cos(a), sin(a))));
		flow = vec4(UV, cos(a + 0.6), facing);
	} else if (layer == 1) {
		// Offset curls along the silhouette and wind-blown dust at street level.
		float phase = fract(seed.x + t * (0.31 + 0.19 * seed.w));
		bool low = id < 40.0;
		float h = low ? 0.014 + phase * 0.045 : seed.y * 0.86 + phase * 0.11;
		float a = TAU * seed.z + t * (1.63 - h * 0.9);
		float off = low ? (1.0 - phase) * 11.0 : 0.14 * radius(h);
		vec3 anchor = channel(h, a, off);
		vec2 scale = low ? vec2(6.2, 3.1) : vec2(4.8, 6.2) + 0.44 * radius(h);
		// A camera entering a puff should not pay for a full-screen translucent quad.
		float eye = length(CAMERA_POSITION_WORLD - NODE_POSITION_WORLD - anchor);
		float extent = smoothstep(2.0, 8.0, eye);
		vec2 p = (UV - 0.5) * scale * (0.82 + 0.68 * seed.w) * storm.y * extent;
		VERTEX = anchor + INV_VIEW_MATRIX[0].xyz * p.x - INV_VIEW_MATRIX[1].xyz * p.y;
		flow = vec4(seed.z, seed.y - phase * 0.11, h, sin(a + 0.8));
		opacity *= sin(phase * PI) * smoothstep(0.0, 0.11, 1.0 - h) * extent;
		tint = low ? vec3(0.68, 0.78, 0.69) : mix(vec3(0.008, 0.073, 0.112), vec3(0.19, 0.65, 0.6), seed.w);
	} else if (layer == 2) {
		// Every strand traces a fresh arc up the flank. Shorter, wider
		// scrolls curve in from outside the foot of the funnel.
		float phase = fract(seed.x + t * (0.25 + 0.23 * seed.y));
		float u = UV.x;
		float arc = u * (1.3 + 3.0 * seed.z);
		bool low = id < 34.0;
		float h = low ? 0.005 + 0.049 * seed.w + phase * 0.021 + u * 0.018 :
			seed.w * seed.w * 0.83 + phase * 0.09 + arc * 0.027;
		float a = TAU * seed.y + arc + t * (low ? 2.45 : 1.65 - 1.05 * seed.w);
		float off = low ? 15.0 * (1.0 - u) * (1.0 - phase) : 0.2 + 0.28 * radius(h) * seed.z;
		h += sin(a * 2.0 - t * 1.4) * 0.004;
		h += (UV.y - 0.5) * (0.002 + 0.012 * seed.x * seed.x) * (0.4 + h);
		VERTEX = channel(h, a, off);
		tint = mix(vec3(0.055, 1.25, 0.85), vec3(1.48, 1.85, 1.67), seed.x);
		opacity *= sin(phase * PI) * smoothstep(0.0, 0.09, 1.0 - h);
	} else {
		// Leaves spin around a tangent and drift away in the upper air.
		float phase = fract(seed.x + t * (0.11 + 0.15 * seed.w));
		float h = 0.01 + phase * phase * (0.09 + 0.63 * seed.y * seed.y);
		float a = TAU * seed.z + phase * (12.0 + 11.0 * seed.x);
		float off = 2.0 + 22.0 * exp(-phase * 8.0) + seed.w * 6.0;
		vec3 radial = vec3(cos(a), 0.0, sin(a));
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 tangent = vec3(-radial.z, 0.0, radial.x);
		float spin = id + t * (3.0 + 7.0 * seed.z);
		vec3 width = cos(spin) * up + sin(spin) * radial;
		vec3 lengthwise = normalize(tangent + 0.55 * up * sin(spin * 0.61));
		vec2 uv = UV - 0.5;
		VERTEX = channel(h, a, off) + (0.13 + 0.37 * seed.w) * (lengthwise * uv.x + width * uv.y * 0.55);
		tint = mix(vec3(0.015, 0.11, 0.076), vec3(0.92, 0.57, 0.105), seed.z);
		if (seed.y > 0.68) {
			tint = vec3(0.64, 2.45, 1.65);
		}
		opacity *= sin(phase * PI);
	}
}

void fragment() {
	vec3 color = tint;
	float density = opacity;
	if (layer == 0) {
		float h = flow.y;
		vec2 swirl = vec2(flow.x - storm.x * 0.21 - h * 1.64, h * 2.9 - storm.x * 0.23);
		float mass = texture(gusts, swirl).r;
		float wisps = texture(gusts, vec2(swirl.x * 2.0, swirl.y * 2.3 + mass * 0.14)).r;
		float bands = texture(gusts, vec2(swirl.x - 0.07 * storm.x, swirl.y * 5.0 + mass * 0.25)).r;
		float cloud = mass * 0.52 + wisps * 0.35 + bands * 0.13;
		float sun = clamp(0.34 + 0.29 * flow.z + (cloud - 0.5) * 1.85, 0.0, 1.0);
		color = mix(vec3(0.006, 0.034, 0.062), vec3(0.166, 0.68, 0.58), sun * sun);
		color += vec3(0.48, 0.95, 0.88) * smoothstep(0.55, 0.87, bands) * smoothstep(0.36, 0.7, wisps);
		density *= smoothstep(0.0, 0.035, h) * smoothstep(0.0, 0.22, 1.0 - h);
		density *= 0.33 + 0.52 * smoothstep(0.22, 0.61, cloud);
		density *= mix(0.32, 1.0, smoothstep(0.0, 0.49, flow.w + 0.16 * (cloud - 0.5)));
	} else if (layer == 1) {
		float puff = texture(gusts, UV * vec2(0.38, 0.25) + flow.xy).r;
		float rim = length(UV - 0.5);
		density *= 0.38 * (1.0 - smoothstep(0.03, 0.5, rim)) * smoothstep(0.23, 0.7, puff);
		color += vec3(0.24, 0.45, 0.41) * (puff + 0.21 * flow.w);
	} else if (layer == 2) {
		float strand = sin(UV.y * PI);
		density *= strand * strand * sin(UV.x * PI);
	} else {
		density *= smoothstep(0.0, 0.12, sin(UV.x * PI) * 0.48 - abs(UV.y - 0.5));
	}
	// The eye remains navigable. Fade nearby geometry as it crosses the lens.
	float distance_to_eye = length(CAMERA_POSITION_WORLD.xz - NODE_POSITION_WORLD.xz);
	float outside = smoothstep(3.0, 22.0, distance_to_eye);
	if (layer == 2) {
		density *= mix(0.42, 0.86, outside);
	}
	float near = smoothstep(1.4, 6.5, length(VERTEX));
	ALBEDO = color;
	ALPHA = clamp(density * near * mix(layer == 3 ? 0.52 : 0.12, 1.0, outside), 0.0, 1.0);
}
