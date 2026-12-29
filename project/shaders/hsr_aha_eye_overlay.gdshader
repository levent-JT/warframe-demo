shader_type spatial;
// Translucent eye sparkle sheen (目光2) & soft upper-lid depth shadow (目影) for 星神★阿哈
// Runs identical fit_costume(VERTEX, CUSTOM1) blink deformation so highlights track eyelids 1:1.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform sampler2D overlay_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_tex = true;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 0.72);

varying vec2 v_uv;

#include "garment_fit.gdshaderinc"

void vertex() {
	VERTEX = fit_costume(VERTEX, CUSTOM1);
	v_uv = UV;
}

void fragment() {
	vec4 sample_c = use_tex ? texture(overlay_tex, v_uv) : vec4(1.0);
	ALBEDO = sample_c.rgb * tint_color.rgb;
	ALPHA = clamp(sample_c.a * tint_color.a, 0.0, 1.0);
}
