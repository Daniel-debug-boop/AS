shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// A lightweight animated normal-water material. It is not a full refraction or SSR system.
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.12, 0.34, 0.38);
uniform vec3 deep_color : source_color = vec3(0.025, 0.12, 0.20);
uniform float normal_scale : hint_range(0.1, 16.0) = 2.0;
uniform float wave_speed : hint_range(0.0, 2.0) = 0.18;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.7;
uniform float water_alpha : hint_range(0.05, 1.0) = 0.88;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.0;

void fragment() {
	vec2 drift_a = vec2(TIME * wave_speed, TIME * wave_speed * 0.43);
	vec2 drift_b = vec2(-TIME * wave_speed * 0.61, TIME * wave_speed * 0.29);
	vec3 n_a = texture(normal_a, UV * normal_scale + drift_a).rgb * 2.0 - 1.0;
	vec3 n_b = texture(normal_b, UV * normal_scale * 1.73 + drift_b).rgb * 2.0 - 1.0;
	vec3 combined_normal = normalize(vec3(
		(n_a.xy + n_b.xy) * 0.5 * normal_strength,
		max((n_a.z + n_b.z) * 0.5, 0.15)
	));
	NORMAL_MAP = combined_normal * 0.5 + 0.5;

	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, fresnel_power);
	ALBEDO = mix(shallow_color, deep_color, clamp(0.28 + fresnel * 0.65, 0.0, 1.0));
	ROUGHNESS = mix(0.18, 0.08, fresnel);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = water_alpha;
}
