shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

instance uniform float bolt_fade = 1.0;

void fragment() {
	float tip = clamp(UV.y, 0.0, 1.0);
	float core = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.35);
	float head = smoothstep(0.06, 0.94, tip);

	vec3 outer_sheath = vec3(1.10, 0.34, 0.07);
	vec3 hot_core = vec3(3.35, 2.55, 1.38);
	ALBEDO = mix(outer_sheath, hot_core, clamp(core * 0.85 + pow(tip, 2.6) * 0.45, 0.0, 1.0));

	float body_alpha = (0.38 + 0.62 * core) * pow(head, 1.30);
	ALPHA = clamp(body_alpha * bolt_fade * 0.94, 0.0, 1.0);
}
