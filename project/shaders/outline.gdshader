shader_type spatial;
// Gen-3 Crisp Dark-Emerald Distance-Clamped Inverted-Hull Ink Outline for Nahida (纳西妲)
// Perspective + Orthogonal showcase camera support, smooth normal guard, ACES calibrated ink
render_mode unshaded, cull_front;

uniform sampler2D light_map : filter_linear, repeat_enable;

uniform bool use_smooth_normal = false;
uniform float outline_width = 0.90;
uniform vec4 outline_width_params = vec4(0.6, 12.0, 0.092, 0.25);
uniform float outline_z_offset = 0.08;
uniform vec2 screen_offset = vec2(0.0, 0.0);
uniform vec4 outline_color : source_color = vec4(0.24, 0.17, 0.15, 1.0);
uniform vec4 outline_color2 : source_color = vec4(0.10, 0.24, 0.16, 1.0);
uniform vec4 outline_color3 : source_color = vec4(0.14, 0.26, 0.21, 1.0);
uniform vec4 outline_color4 : source_color = vec4(0.25, 0.18, 0.16, 1.0);
uniform vec4 outline_color5 : source_color = vec4(0.11, 0.23, 0.18, 1.0);
uniform float outline_exposure = 0.70;

varying vec2 base_uv;

#include "npr_math.gdshaderinc"
#include "outline_common.gdshaderinc"

#include "garment_fit.gdshaderinc"

void vertex() {
	VERTEX = fit_costume(VERTEX, CUSTOM1);
	base_uv = UV;

	vec3 smooth_n = use_smooth_normal ? outline_normal(NORMAL, TANGENT, BINORMAL, CUSTOM0.xyz) : safe_normalize(NORMAL);
	vec3 normal_vs = safe_normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * smooth_n);
	vec3 position_vs = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float v_weight = COLOR.a > 0.01 ? COLOR.a : 0.75;
	vec2 pixels = outline_width < 0.65 ? vec2(0.65, 1.15) : (outline_width < 0.89 ? vec2(0.8, 1.55) : vec2(1.0, 1.85));
	float width = ink_width(position_vs.z, PROJECTION_MATRIX, VIEWPORT_SIZE.y, outline_width * v_weight, outline_width_params, pixels);

	float xy_len = length(normal_vs.xy);
	vec3 extrude_xy = (xy_len > 1.0e-4) ? vec3(normal_vs.xy / xy_len, 0.0) : vec3(0.0);
	position_vs += 0.01 * outline_z_offset * safe_normalize(position_vs);
	position_vs += width * extrude_xy;

	POSITION = PROJECTION_MATRIX * vec4(position_vs, 1.0);
	POSITION.xy += screen_offset * POSITION.w;
}

void fragment() {
	vec4 light_map_col = texture(light_map, base_uv);
	float material = light_map_col.a;

	vec4 color = outline_color5;
	color = mix(color, outline_color4, step(0.2, material));
	color = mix(color, outline_color3, step(0.4, material));
	color = mix(color, outline_color2, step(0.6, material));
	color = mix(color, outline_color, step(0.8, material));

	ALBEDO = color.rgb * outline_exposure;
}
