shader_type spatial;
// Gen-3 Authentic HoYoverse Forward+ Cel Shader for Nahida (Single-Sided)
// Pure view-space Forward+ light() with real 4096 cast shadow reception, Face SDF + SSS, emerald eyes.
render_mode cull_back, ambient_light_disabled;

#include "toon_common.gdshaderinc"

varying vec2 v_response;
varying vec4 v_material;

void fragment() {
	vec2 uv = base_uv;
	vec3 n_ws = safe_normalize(world_normal);

	float curve = cloth_curve(dFdx(world_pos), dFdy(world_pos), dFdx(world_normal), dFdy(world_normal), 0.040);
	float detail = inv_smoothstep(0.55, 2.8, length(fwidth(uv)) * 150.0);
	vec4 light_sample = texture(light_map, uv);
	v_material = light_sample;
	v_response = vec2(curve * (dot(n_ws, world_normal) >= 0.0 ? 1.0 : -1.0), detail);
	vec3 base_exp;
	vec3 shadow_floor;
	vec3 emis;
	vec3 mapped_n;
	eval_nahida_fragment(uv, n_ws, curve, light_sample, base_exp, shadow_floor, emis, mapped_n);

	NORMAL = safe_normalize((VIEW_MATRIX * vec4(mapped_n, 0.0)).xyz);
	float fw = clamp(flash_amount, 0.0, 1.0);
	ALBEDO = base_exp;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = mix(shadow_floor + emis, flash_color, fw);
}

void light() {
	vec3 n_vs = safe_normalize(NORMAL);
	vec3 v_vs = safe_normalize(VIEW);
	vec3 l_vs = safe_normalize(LIGHT);
	float visibility = 1.0 - clamp(flash_amount, 0.0, 1.0);
	if (is_key_light(LIGHT_IS_DIRECTIONAL, l_vs, v_main_l_vs)) {
		vec3 diff_f;
		vec3 spec_add;
		float real_shadow = smoothstep(0.18, 0.72, ATTENUATION);
		eval_nahida_light_vs(base_uv, ALBEDO, n_vs, v_vs, l_vs, real_shadow, v_vert_color.rgb, v_response, v_material, diff_f, spec_add);
		SPECULAR_LIGHT += key_radiance(ALBEDO, diff_f, spec_add, LIGHT_COLOR) * visibility;
	} else {
		float guard = is_face ? 0.32 : 1.0;
		vec3 fill = fill_response(n_vs, v_vs, l_vs, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT = add_fill(DIFFUSE_LIGHT, fill, guard * visibility);
	}
}
