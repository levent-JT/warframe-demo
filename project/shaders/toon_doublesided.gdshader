shader_type spatial;
// Gen-3 Authentic HoYoverse Forward+ Cel Shader for Nahida (Double-Sided Dress / Leaf Cape)
// Pure view-space Forward+ light() with directional shadow reception, SSS terminator glow.
render_mode cull_disabled, ambient_light_disabled;

#include "toon_common.gdshaderinc"

// The same vertex normal selects the atlas in both stages, before normal mapping.
void fragment() {
	bool front = dot(v_raw_normal_vs, VIEW) >= 0.0;
	vec2 uv = front ? base_uv : back_uv;
	vec3 n_ws = safe_normalize(front ? world_normal : -world_normal);
	float curve = cloth_curve(dFdx(world_pos), dFdy(world_pos), dFdx(world_normal), dFdy(world_normal), 0.040);
	vec4 light_sample = texture(light_map, uv);
	vec3 base_exp;
	vec3 shadow_floor;
	vec3 emis;
	vec3 mapped_n;
	eval_nahida_fragment(uv, n_ws, curve, light_sample, base_exp, shadow_floor, emis, mapped_n);

	NORMAL = safe_normalize((VIEW_MATRIX * vec4(mapped_n, 0.0)).xyz);
	float fw = clamp(flash_amount, 0.0, 1.0);
	ALBEDO = base_exp;
	METALLIC = 0.0;
	// Raised folds have a narrower satin lobe. This pass is cloth only.
	ROUGHNESS = 0.94 - 0.05 * (front ? curve : -curve);
	SPECULAR = 0.0;
	EMISSION = mix(shadow_floor + emis, flash_color, fw);
}

void light() {
	vec3 n_vs = safe_normalize(NORMAL);
	vec3 v_vs = safe_normalize(VIEW);
	vec3 l_vs = safe_normalize(LIGHT);
	vec2 uv = dot(v_raw_normal_vs, VIEW) >= 0.0 ? base_uv : back_uv;
	vec4 material_sample = texture(light_map, uv);
	float fold = clamp((0.94 - ROUGHNESS) * 20.0, -1.0, 1.0);
	float visibility = 1.0 - clamp(flash_amount, 0.0, 1.0);
	if (is_key_light(LIGHT_IS_DIRECTIONAL, l_vs, v_main_l_vs)) {
		vec3 diff_f;
		vec3 spec_add;
		float real_shadow = smoothstep(0.18, 0.72, ATTENUATION);
		eval_nahida_light_vs(uv, ALBEDO, n_vs, v_vs, l_vs, real_shadow, v_vert_color.rgb, vec2(fold, 0.0), material_sample, diff_f, spec_add);
		SPECULAR_LIGHT += key_radiance(ALBEDO, diff_f, spec_add, LIGHT_COLOR) * visibility;
	} else {
		float guard = is_face ? 0.32 : 1.0;
		vec3 fill = fill_response(n_vs, v_vs, l_vs, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT = add_fill(DIFFUSE_LIGHT, fill, guard * visibility);
	}
}
