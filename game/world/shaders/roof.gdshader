shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Tiled roofs. UV is (meters along the ridge, meters up the slope), COLOR is the sRGB tile color.

uniform sampler2D tile_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_texture : filter_linear_mipmap, repeat_enable;
// Meters covered by one texture repeat of 8 x 8 tiles.
uniform vec2 tile_size = vec2(2.4, 2.8);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 detail = texture(tile_texture, vec2(UV.x, -UV.y) / tile_size).rgb;
	float weather = texture(macro_texture, world_position.xz / 19.0).b;
	ALBEDO = COLOR.rgb * detail * 1.5 * mix(0.8, 1.12, weather);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
}
