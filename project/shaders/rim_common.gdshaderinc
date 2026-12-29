float linearize_depth(vec2 suv, float raw_d, mat4 inv_proj) {
	if (raw_d <= 0.00001) {
		return 1000.0;
	}
	vec4 vp = inv_proj * vec4(suv * 2.0 - 1.0, raw_d, 1.0);
	if (abs(vp.w) < 1e-5) {
		return 1000.0;
	}
	return -(vp.z / vp.w);
}

vec2 rim_probe(vec2 uv, vec3 n, float pixels, vec2 size_px) {
	vec2 dir = vec2(n.x, -n.y);
	dir *= inversesqrt(max(dot(dir, dir), 0.00001));
	return clamp(uv + dir * pixels / max(size_px, vec2(1.0)), vec2(0.001), vec2(0.999));
}

float rim_edge(float front, float neighbor, float lo, float hi) {
	return smoothstep(lo, max(lo + 0.00001, hi), neighbor - front);
}
