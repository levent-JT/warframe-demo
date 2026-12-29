#include "npr_math.gdshaderinc"
#include "rim_common.gdshaderinc"

// Band-limitable procedural micro-hex weave: x = seam distance [0..1], y = cell dome [0..1]
vec2 hex_weave(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float edge = max(abs(gv.x), dot(abs(gv), vec2(0.5, 0.8660254)));
	float seam = clamp((0.5 - edge) * 2.0, 0.0, 1.0);
	float dome = clamp(1.0 - dot(gv, gv) * 3.4, 0.0, 1.0);
	return vec2(seam, dome);
}


float sample_linear_depth(vec2 suv, mat4 inv_proj, float cur_depth) {
	vec2 uv = clamp(suv, vec2(0.001), vec2(0.999));
	float raw = textureLod(depth_tex, uv, 0.0).r;
	return raw <= 0.00001 ? cur_depth + 10.0 : linearize_depth(uv, raw, inv_proj);
}

float bevel_mask(vec3 normal_width, float gain, float lo, float eligible) {
	return smoothstep(lo, lo + 0.58, length(normal_width) * gain) * eligible;
}

vec3 relief_normal(vec3 n, vec3 dpdx, vec3 dpdy, vec2 dh, float strength, float limit) {
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	float fade = smoothstep(1e-8, 4e-8, abs(det));
	vec3 slope = (dh.x * r1 + dh.y * r2) * (sign(det) * strength * fade / max(abs(det), 1e-8));
	return safe_normalize(n - slope * min(1.0, limit / max(length(slope), 0.00001)));
}
