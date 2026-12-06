shader_type spatial;
render_mode cull_disabled;

// Use on foliage meshes with UVs and enough vertices for smooth bending.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float alpha_clip : hint_range(0.0, 1.0) = 0.45;
uniform float foliage_height : hint_range(0.01, 20.0) = 2.0;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.12;
uniform float wind_speed : hint_range(0.0, 8.0) = 1.5;
uniform float wind_scale : hint_range(0.01, 4.0) = 0.35;
uniform float wind_exponent : hint_range(0.5, 4.0) = 1.6;
uniform vec2 wind_direction = vec2(1.0, 0.25);

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_weight = pow(
		clamp(VERTEX.y / max(foliage_height, 0.01), 0.0, 1.0),
		wind_exponent
	);
	vec2 direction = normalize(wind_direction);
	float phase = dot(world_position.xz, direction) * wind_scale + TIME * wind_speed;
	float gust = sin(phase) * 0.75 + sin(phase * 0.47 + 1.7) * 0.25;
	float bend = gust * wind_strength * height_weight;
	VERTEX.xz += direction * bend;
}

void fragment() {
	vec4 leaf = texture(albedo_texture, UV);
	ALBEDO = leaf.rgb;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_clip;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	ROUGHNESS = 0.82;
}
