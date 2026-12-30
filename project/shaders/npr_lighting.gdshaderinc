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

// Reconstruct the exact live deformed view-space hair strand flow tangent from rest-height gradient
// so Angel-Ring highlights bend seamlessly along streaming hair locks during sprint, slide & bullet jump!
vec3 live_hair_up(vec3 dp_dx, vec3 dp_dy, float rest_y, vec3 fallback_up) {
	// Evaluate the quad gradient before any per-fragment degeneracy fallback.
	vec2 height_grad = vec2(dFdx(rest_y), dFdy(rest_y));
	vec3 nf = cross(dp_dx, dp_dy);
	float n2 = dot(nf, nf);
	if (n2 < 1.0e-12) {
		return fallback_up;
	}
	vec3 n_tri = nf * inversesqrt(n2);
	vec3 grad_y = cross(dp_dy, n_tri) * height_grad.x + cross(n_tri, dp_dx) * height_grad.y;
	float g2 = dot(grad_y, grad_y);
	if (g2 < 1.0e-10) {
		return fallback_up;
	}
	vec3 live_dir = grad_y * inversesqrt(g2);
	float conf = smoothstep(1.0e-10, 1.0e-6, g2) * smoothstep(-0.35, 0.20, dot(live_dir, fallback_up));
	return safe_normalize(mix(fallback_up, live_dir, conf * 0.72));
}

// Project live strand-up into the surface plane. Dual shifted Kajiya-Kay lobes (primary silk + shifted scatter).
vec2 hair_lobes(vec3 n, vec3 up, vec3 h, float shift, float detail) {
	vec3 axis = n * dot(up, n) - up;
	float confidence = smoothstep(0.002, 0.08, dot(axis, axis));
	vec3 strand = safe_normalize(axis);
	vec3 t1 = safe_normalize(strand + n * (0.14 + shift * detail));
	vec3 t2 = safe_normalize(strand - n * (0.18 + 0.65 * shift * detail));
	float a = pow(max(0.0, 1.0 - npr_sq(dot(t1, h))), mix(9.0, 18.0, detail));
	float b = pow(max(0.0, 1.0 - npr_sq(dot(t2, h))), mix(4.5, 7.5, detail));
	return vec2(a, b * 0.44) * confidence * mix(0.62, 1.0, detail);
}

float hair_band(vec3 n, vec3 up, vec3 l, vec3 v, float shift, float center, float detail) {
	vec3 h = safe_normalize(l + v);
	float offset = dot(up, n) - center - 0.13 * dot(up, h) + shift * detail;
	float primary_ring = inv_smoothstep(0.028, 0.102, abs(offset));
	float secondary_ring = 0.36 * inv_smoothstep(0.075, 0.225, abs(offset - 0.055));
	vec2 lobes = hair_lobes(n, up, h, shift, detail);
	return primary_ring * (0.56 + 0.52 * lobes.x) + secondary_ring * (0.35 + 0.45 * lobes.y) + lobes.y * 0.54;
}

// Sun-backlit translucent silk halo along hair silhouettes & wispy tips!
float hair_backlit_rim(vec3 n, vec3 v, vec3 l, float tip_mask) {
	float ndv = max(dot(n, v), 0.0);
	float rim = pow(clamp(1.0 - ndv, 0.0, 1.0), 2.5);
	float back = pow(clamp(dot(-l, v), 0.0, 1.0), 2.0);
	float side_wrap = smoothstep(-0.35, 0.65, -dot(n, l));
	return rim * (0.32 + 0.68 * back * side_wrap) * (0.48 + 0.52 * tip_mask);
}
