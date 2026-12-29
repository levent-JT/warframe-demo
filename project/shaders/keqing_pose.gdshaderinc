mat2 turn2(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}


void apply_head_pose(inout vec3 p, inout vec3 n) {
	float torso = smoothstep(0.84, 1.18, p.y);
	p.y += pose.x * 0.008 * torso;
	p.z -= pose2.y * 0.032 * torso;

	// 5. Head tracking (yaw + idle tilt + CRIT headshot chin-up snap-back)
	float head = smoothstep(1.235, 1.275, p.y);
	if (head > 0.001) {
		vec3 hpiv = vec3(0.0, 1.375, 0.018);
		mat2 r_yaw = turn2(-pose.z * head);
		mat2 r_tilt = turn2(pose.w * head);
		mat2 r_pitch = turn2(-pose2.z * 0.24 * head);
		vec3 rel = p - hpiv;
		rel.yz = r_pitch * rel.yz;
		rel.xz = r_yaw * rel.xz;
		rel.xy = r_tilt * rel.xy;
		n.yz = r_pitch * n.yz;
		n.xz = r_yaw * n.xz;
		n.xy = r_tilt * n.xy;
		p = hpiv + rel;
	}
}

void apply_keqing_pose(inout vec3 p, inout vec3 n) {
	float side = smoothstep(-0.015, 0.015, p.x) * 2.0 - 1.0;
	float step_x = pose.y * side;

	// 1. Agile shoulder-width combat stance + dynamic stride (legs/boots only)
	bool is_leg_mesh = (part_type == 6 || part_type == 10 || part_type == 12);
	if (is_leg_mesh) {
		float foot = 1.0 - smoothstep(0.10, 0.80, p.y);
		p.x += side * foot * 0.044;
		p.z += side * foot * 0.030;
		p.x += pose.y * foot * 0.132;
		p.y += max(0.0, step_x) * foot * 0.072;
		p.z += step_x * foot * 0.048;
	}

	// 2. Natural 2-stage Shoulder + Elbow Bend (gloved hands, arm skin, and puffed upper sleeves)
	if (part_type == 6 || part_type == 11 || part_type == 12) {
		float arm = 0.0;
		if (part_type == 6) {
			arm = smoothstep(0.26, 0.31, abs(p.x));
		} else if (part_type == 12) {
			arm = smoothstep(0.120, 0.155, abs(p.x));
		} else {
			arm = smoothstep(0.125, 0.195, abs(p.x))
				* smoothstep(0.95, 1.06, p.y)
				* smoothstep(-0.14, -0.04, p.z);
		}
		if (arm > 0.001) {
			vec3 sh = vec3(side * 0.122, 1.155, -0.008);
			vec3 el = vec3(side * 0.252, 1.015, -0.008);
			vec3 arm_dir = vec3(side * 0.709, -0.705, 0.010);

			if (part_type == 6 || part_type == 12) {
				float s_arm = dot(p - sh, arm_dir);
				float fw = smoothstep(0.155, 0.250, s_arm) * arm;
				if (fw > 0.001) {
					float el_flex = (0.54 + 0.08 * side + 0.025 * pose.x - 0.12 * step_x + 0.16 * pose2.y) * fw;
					float el_in = (0.44 + 0.06 * side + 0.020 * pose.x - 0.06 * step_x + 0.08 * pose2.y) * fw;
					mat2 r_ef = turn2(-el_flex);
					mat2 r_ei = turn2(side * el_in);
					vec3 rel_e = p - el;
					rel_e.yz = r_ef * rel_e.yz;
					rel_e.xz = r_ei * rel_e.xz;
					n.yz = r_ef * n.yz;
					n.xz = r_ei * n.xz;
					p = el + rel_e;
				}
			}

			float drop_a = side * (-0.36 + 0.015 * side + 0.020 * pose.x + 0.12 * pose2.y) * arm;
			float swing_a = ((0.06 + 0.03 * side) + step_x * 0.22 - pose2.y * 0.14) * arm;
			mat2 r_drop = turn2(drop_a);
			mat2 r_swing = turn2(swing_a);
			vec3 rel_s = p - sh;
			rel_s.xy = r_drop * rel_s.xy;
			rel_s.yz = r_swing * rel_s.yz;
			n.xy = r_drop * n.xy;
			n.yz = r_swing * n.yz;
			p = sh + rel_s;
		}
	}

	// 3. Flowing secondary motion: twin-tails, hair locks, ribbons, back cloak, pleated skirt
	if (part_type == 5) {
		float tail_w = clamp((1.38 - p.y) / 0.52, 0.0, 1.0);
		float wv = sin(pose2.x * 2.8 + p.y * 5.2 + p.x * 3.5);
		p.x += tail_w * (-pose2.w * 0.056 - pose.y * 0.036 + wv * 0.014);
		p.z += tail_w * (-0.016 * abs(pose2.w) - 0.028 * pose2.y + cos(pose2.x * 2.3 + p.y * 4.2) * 0.010);
	} else if (part_type == 4) {
		float lock_w = clamp((1.35 - p.y) / 0.14, 0.0, 1.0);
		p.x += lock_w * (-pose2.w * 0.016 + sin(pose2.x * 3.2 + p.x * 6.0) * 0.004);
	} else if (part_type == 9) {
		float rib_w = clamp((1.04 - p.y) / 0.36, 0.0, 1.0);
		float wv = sin(pose2.x * 3.3 + p.y * 6.5 + p.x * 4.0);
		p.x += rib_w * (-pose2.w * 0.060 + wv * 0.016);
		p.z += rib_w * (-0.025 * abs(pose2.w) + cos(pose2.x * 2.7 + p.y * 5.0) * 0.012);
	} else if (part_type == 11) {
		float cloak_w = clamp((-0.08 - p.z) / 0.36, 0.0, 1.0);
		float wv = sin(pose2.x * 2.6 + p.y * 5.0 + p.x * 4.5);
		p.x += cloak_w * (-pose2.w * 0.048 + wv * 0.013);
		p.y += cloak_w * (0.016 * abs(pose2.w) + 0.006 * cos(pose2.x * 2.4 + p.x * 5.0));
	} else if (part_type == 13) {
		float hem_w = clamp((1.01 - p.y) / 0.28, 0.0, 1.0);
		float wv = sin(pose2.x * 2.7 + p.x * 6.0);
		p.x += hem_w * (pose.y * 0.044 - pose2.w * 0.022 + wv * 0.007);
		p.z += hem_w * (0.016 * abs(pose.y) + 0.008 * pose.x);
	}
	apply_head_pose(p, n);
}
