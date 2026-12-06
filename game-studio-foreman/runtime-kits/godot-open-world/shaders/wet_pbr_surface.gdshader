shader_type spatial;

// Designed for asphalt, stone and concrete. Wetness changes roughness and albedo;
// reflections still come from the active sky/ReflectionProbe or Forward+ SSR.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D puddle_mask_texture : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform float wetness : hint_range(0.0, 1.0) = 0.55;
uniform float puddle_mask_strength : hint_range(0.0, 1.0) = 0.75;
uniform float wet_roughness : hint_range(0.03, 0.5) = 0.08;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	float puddle_mask = texture(puddle_mask_texture, UV).r;
	float local_wetness = clamp(
		wetness * mix(1.0, puddle_mask, puddle_mask_strength),
		0.0,
		1.0
	);

	vec3 dry_albedo = texture(albedo_texture, UV).rgb;
	float dry_roughness = texture(roughness_texture, UV).r;
	vec3 sampled_normal = texture(normal_texture, UV).rgb;

	ALBEDO = dry_albedo * (1.0 - 0.22 * local_wetness);
	NORMAL_MAP = sampled_normal;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = clamp(mix(dry_roughness, wet_roughness, local_wetness), 0.03, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
