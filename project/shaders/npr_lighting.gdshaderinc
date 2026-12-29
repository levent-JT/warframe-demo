// All directions here are view-space. The studio swaps the global key with the sun.
bool is_key_light(bool directional, vec3 l, vec3 key_dir) {
	return directional && dot(l, safe_normalize(key_dir)) > 0.999;
}

vec3 key_response(vec3 color) {
	vec3 energy = max(color / PI, vec3(0.0));
	float peak = max(energy.r, max(energy.g, energy.b));
	vec3 tint = mix(vec3(1.0), energy / max(peak, 0.0001), 0.35);
	return tint * (1.24 * peak / (0.31 + peak));
}

vec3 fill_response(vec3 n, vec3 v, vec3 l, vec3 color, float att, bool directional) {
	float wrap = smoothstep(-0.15, 0.55, dot(n, l));
	float edge = pow(clamp(1.0 - dot(n, v), 0.0, 1.0), 3.4);
	vec3 energy = max(color, vec3(0.0));
	return energy / (energy + vec3(3.5)) * clamp(att, 0.0, 1.0)
		* (directional ? 0.48 : 1.0) * (wrap * 0.030 + edge * 0.044);
}

// The key includes albedo and uses the additive specular output. Only fills
// accumulate in the diffuse output, so their budget is independent of light order.
vec3 key_radiance(vec3 albedo, vec3 diffuse, vec3 spec, vec3 color) {
	return (albedo * max(diffuse, vec3(0.0)) + soft_peak(spec, 0.42, 0.48)) * key_response(color);
}

vec3 add_fill(vec3 accumulated, vec3 fill, float weight) {
	return min(accumulated + fill * weight, vec3(0.105 * weight));
}

float skin_boundary(float terminator, float lit, float shadow) {
	float penumbra = 4.0 * shadow * (1.0 - shadow);
	return clamp(terminator * mix(0.22, 0.95, shadow) + penumbra * lit * 0.26, 0.0, 1.0);
}

float face_field(sampler2D sdf, vec2 uv, float side) {
	float a = textureLod(sdf, uv, 0.0).r;
	float b = textureLod(sdf, vec2(1.0 - uv.x, uv.y), 0.0).r;
	return mix(a, b, smoothstep(-0.12, 0.12, side));
}

// Project head-down into the strand plane. Two shifted lobes share its half vector.
vec2 hair_lobes(vec3 n, vec3 up, vec3 h, float shift, float detail) {
	vec3 axis = n * dot(up, n) - up;
	float confidence = smoothstep(0.002, 0.08, dot(axis, axis));
	vec3 strand = safe_normalize(axis);
	vec3 t1 = safe_normalize(strand + n * (0.16 + shift * detail));
	vec3 t2 = safe_normalize(strand - n * (0.14 + 0.5 * shift * detail));
	float a = pow(max(0.0, 1.0 - npr_sq(dot(t1, h))), mix(7.0, 14.0, detail));
	float b = pow(max(0.0, 1.0 - npr_sq(dot(t2, h))), 5.0);
	return vec2(a, b * 0.36) * confidence * mix(0.58, 1.0, detail);
}

float hair_band(vec3 n, vec3 up, vec3 l, vec3 v, float shift, float center, float detail) {
	vec3 h = safe_normalize(l + v);
	float offset = dot(up, n) - center - 0.13 * dot(up, h) + shift * detail;
	float ring = inv_smoothstep(0.035, 0.116, abs(offset)) + 0.30 * inv_smoothstep(0.08, 0.235, abs(offset));
	vec2 lobes = hair_lobes(n, up, h, shift, detail);
	return ring * (0.52 + 0.46 * lobes.x) + lobes.y * 0.58;
}
