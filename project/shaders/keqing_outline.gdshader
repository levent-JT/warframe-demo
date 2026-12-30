shader_type spatial;
// Gen-3 Razor-Thin Distance-Clamped Inverted-Hull Anime Outline Pass for Keqing & Atelier Cast
// Runs the EXACT vertex-for-vertex identical 2-stage pose deformation + garment_fit + face_acting
// as keqing_toon.gdshader so the outline shell stays 100% locked with zero gap or swimming.
render_mode unshaded, cull_front;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;

uniform bool player_skin = false;
uniform int part_type = 0;
uniform float outline_width = 0.92;
uniform vec4 outline_width_params = vec4(0.6, 12.0, 0.092, 0.25);
uniform float outline_z_offset = 0.08;
// Refined deep indigo-violet anime ink calibrated for Forward+ ACES
uniform vec4 outline_color : source_color = vec4(0.11, 0.085, 0.20, 1.0);
uniform float albedo_tint_mix = 0.26;
uniform float outline_exposure = 0.72;

uniform vec4 pose = vec4(0.0);
uniform vec4 pose2 = vec4(0.0);

varying vec2 v_uv;

#include "npr_math.gdshaderinc"
#include "keqing_pose.gdshaderinc"
#include "outline_common.gdshaderinc"

#include "garment_fit.gdshaderinc"
#include "face_acting.gdshaderinc"

void vertex() {
	VERTEX = fit_costume(VERTEX, CUSTOM1);
	if (player_skin && part_type < 4) VERTEX = shape_face(VERTEX, UV2);
	v_uv = UV;
	vec3 p = VERTEX;
	vec3 n = outline_normal(NORMAL, TANGENT, BINORMAL, CUSTOM0.xyz);
	if (!player_skin) { apply_keqing_pose(p, n); }
	n = safe_normalize(n);

	vec3 pos_vs = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 n_ws = safe_normalize(MODEL_NORMAL_MATRIX * n);
	vec3 n_vs = safe_normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);
	float xy_len = length(n_vs.xy);
	vec3 extrude_xy = (xy_len > 1.0e-4) ? vec3(n_vs.xy / xy_len, 0.0) : vec3(0.0);

	vec2 pixels = part_type < 4 ? vec2(0.65, 1.15) : (part_type < 6 ? vec2(0.8, 1.55) : vec2(1.0, 1.85));
	float width = ink_width(pos_vs.z, PROJECTION_MATRIX, VIEWPORT_SIZE.y, outline_width * mix(0.8, 1.0, COLOR.a), outline_width_params, pixels);
	pos_vs += 0.01 * outline_z_offset * safe_normalize(pos_vs);
	pos_vs += width * extrude_xy;

	POSITION = PROJECTION_MATRIX * vec4(pos_vs, 1.0);
}

void fragment() {
	vec4 tex = texture(albedo_tex, v_uv);
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}
	vec3 ink = mix(outline_color.rgb, tex.rgb * 0.24, albedo_tint_mix);
	ALBEDO = ink * outline_exposure;
}
