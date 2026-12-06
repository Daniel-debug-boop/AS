shader_type spatial;
render_mode world_vertex_coords;

// Bind real, color-managed PBR textures from manifest 04. No texture assets are bundled.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float world_uv_scale : hint_range(0.001, 2.0) = 0.12;
uniform float blend_sharpness : hint_range(1.0, 16.0) = 4.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = VERTEX;
	world_normal = normalize(NORMAL);
}

void fragment() {
	vec3 weights = pow(abs(normalize(world_normal)), vec3(blend_sharpness));
	weights /= max(weights.x + weights.y + weights.z, 0.0001);

	vec3 p = world_position * world_uv_scale;
	vec2 uv_x = p.zy;
	vec2 uv_y = p.xz;
	vec2 uv_z = p.xy;

	vec3 albedo_x = texture(albedo_texture, uv_x).rgb;
	vec3 albedo_y = texture(albedo_texture, uv_y).rgb;
	vec3 albedo_z = texture(albedo_texture, uv_z).rgb;
	ALBEDO = albedo_x * weights.x + albedo_y * weights.y + albedo_z * weights.z;

	float rough_x = texture(roughness_texture, uv_x).r;
	float rough_y = texture(roughness_texture, uv_y).r;
	float rough_z = texture(roughness_texture, uv_z).r;
	ROUGHNESS = clamp(
		rough_x * weights.x + rough_y * weights.y + rough_z * weights.z,
		0.04,
		1.0
	);
	METALLIC = 0.0;
}
