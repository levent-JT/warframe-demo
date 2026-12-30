shader_type spatial;
// Gen-3 HSR / ZZZ Screen-Space Depth-Buffer Silhouette Rim Light Pass (Double-Sided)
// Shared across Nahida double-sided garments AND Keqing / Atelier cast (with optional bot-pose sync)
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_add;

uniform sampler2D base_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;
uniform float rim_offset = 2.1;
uniform float rim_threshold = 0.24;
uniform float rim_intensity = 0.22;
uniform float rim_max_energy = 0.24;
uniform vec3 rim_tint : source_color = vec3(1.0, 0.98, 0.94);

// Optional TargetBot Keqing procedural pose sync (defaults off for Nahida & GPU-skinned Playable Avatars)
uniform bool use_bot_pose = false;
uniform int part_type = 6;
uniform vec4 pose = vec4(0.0);
uniform vec4 pose2 = vec4(0.0);

global uniform vec3 main_light_direction;

varying vec3 world_normal;
varying vec2 base_uv;

#include "npr_math.gdshaderinc"
#include "keqing_pose.gdshaderinc"
#include "rim_common.gdshaderinc"

#include "garment_fit.gdshaderinc"
#include "face_acting.gdshaderinc"

void vertex() {
	VERTEX = fit_costume(VERTEX, CUSTOM1);
	if (part_type == 0 && expression.w > 0.0) VERTEX = shape_face(VERTEX, UV2);
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (use_bot_pose) {
		apply_keqing_pose(p, n);
	}
	VERTEX = p;
	NORMAL = safe_normalize(n);
	world_normal = safe_normalize(MODEL_NORMAL_MATRIX * NORMAL);
	base_uv = UV;
}

void fragment() {
	vec4 tex = texture(base_map, base_uv);
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}

	float frag_depth = -VERTEX.z;
	float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).x;
	float depth = linearize_depth(SCREEN_UV, raw_depth, INV_PROJECTION_MATRIX);
	if (depth < frag_depth - 0.004) {
		discard;
	}

	vec3 n_ws = safe_normalize(FRONT_FACING ? world_normal : -world_normal);
	vec3 normal_vs = safe_normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);
	// Vulkan SCREEN_UV.y goes downward while view-space +Y goes upward -> negate Y!
	vec2 offset_uv = rim_probe(SCREEN_UV, normal_vs, rim_offset, VIEWPORT_SIZE);
	float offset_depth = linearize_depth(offset_uv, textureLod(depth_texture, offset_uv, 0.0).r, INV_PROJECTION_MATRIX);
	float depth_rim = rim_edge(depth, offset_depth, rim_threshold * 0.16, rim_threshold);

	vec3 view_dir = safe_normalize((INV_VIEW_MATRIX * vec4(safe_normalize(-VERTEX), 0.0)).xyz);
	float ndotv = max(dot(n_ws, view_dir), 0.0);
	float fresnel = pow(clamp(1.0 - ndotv, 0.0, 1.0), 2.2);

	vec3 l_dir = safe_normalize(main_light_direction);
	float key_wrap = smoothstep(-0.28, 0.55, dot(n_ws, l_dir));

	vec3 albedo = tex.rgb * base_color.rgb;
	vec3 sun_rim = mix(albedo, rim_tint, 0.66);
	float rim_w = depth_rim * (0.42 + 0.58 * fresnel) * (0.28 + 0.72 * key_wrap) * rim_intensity;
	ALBEDO = min(sun_rim * rim_w, vec3(rim_max_energy));
}
