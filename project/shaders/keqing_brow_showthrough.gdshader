shader_type spatial;
// Wave-2 HoYoverse Eyebrow Show-Through Pass for Keqing & Atelier Cast (Surface 6 `眉` ONLY!)
// Subtly reveals eyebrows behind close front bangs (1.5mm..14cm depth window) while discarding
// unoccluded fragments, rear views, and distant occluders (walls/weapons). Synced vertex-for-vertex
// with fit_costume(), shape_face(), and apply_keqing_pose().
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool player_skin = false;
uniform int part_type = 3;
uniform float alpha_cutoff = 0.42;
uniform float albedo_exposure = 0.70;
uniform float show_through_alpha = 0.32;
uniform float show_through_max_depth = 0.14;

uniform vec4 pose = vec4(0.0);
uniform vec4 pose2 = vec4(0.0);

varying vec2 v_uv;
varying vec3 v_head_fwd_vs;
#include "npr_math.gdshaderinc"
#include "keqing_pose.gdshaderinc"

#include "garment_fit.gdshaderinc"
#include "face_acting.gdshaderinc"

void vertex() {
	VERTEX = fit_costume(VERTEX, CUSTOM1);
	if (player_skin && part_type < 4) {
		VERTEX = shape_face(VERTEX, UV2);
	}
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (!player_skin) {
		apply_head_pose(p, n);
	}
	VERTEX = p;
	NORMAL = safe_normalize(n);
	v_uv = UV;

	vec3 hf = vec3(0.0, 0.0, 1.0);
	if (player_skin) {
		if (dot(outfit_lids, outfit_lids) > 0.1) {
			hf = head_axis(outfit_lids, hf);
		}
	} else {
		mat2 r_yaw = turn2(-pose.z);
		mat2 r_tilt = turn2(pose.w);
		mat2 r_pitch = turn2(-pose2.z * 0.24);
		hf.yz = r_pitch * hf.yz;
		hf.xz = r_yaw * hf.xz;
		hf.xy = r_tilt * hf.xy;
	}
	v_head_fwd_vs = safe_normalize((MODELVIEW_MATRIX * vec4(hf, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, v_uv);
	if (tex.a < alpha_cutoff) {
		discard;
	}

	float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).x;
	if (raw_depth <= 1.0e-6) {
		discard;
	}
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	if (abs(view_pos.w) < 1.0e-5) {
		discard;
	}
	float scene_depth = -(view_pos.z / view_pos.w);
	float brow_depth = -VERTEX.z;
	float occluder_dist = brow_depth - scene_depth;

	// Draw ONLY where front bangs sit 1.5mm..14cm in front of the eyebrow.
	if (occluder_dist < 0.0015 || occluder_dist > show_through_max_depth) {
		discard;
	}

	vec3 view_vs = safe_normalize(-VERTEX);
	vec3 hf_vs = safe_normalize(v_head_fwd_vs);
	// Strictly front hemisphere only so brows never bleed through back of head.
	float face_fade = smoothstep(0.12, 0.48, dot(hf_vs, view_vs));
	float dist_fade = smoothstep(0.0015, 0.005, occluder_dist)
		* inv_smoothstep(show_through_max_depth * 0.60, show_through_max_depth, occluder_dist);

	ALBEDO = tex.rgb * albedo_exposure;
	ALPHA = show_through_alpha * face_fade * dist_fade;
}
