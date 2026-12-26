shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

varying float tip;

void vertex() {
	tip = clamp(0.5 - VERTEX.z, 0.0, 1.0);
	VERTEX.xy *= mix(0.18, 1.0, tip);
}

void fragment() {
	ALBEDO = mix(vec3(1.0, 0.24, 0.035), vec3(1.6, 1.12, 0.44), tip);
	ALPHA = tip * tip * 0.76;
}
