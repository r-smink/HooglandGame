shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Tiled roofs. UV is (meters along the ridge, meters up the slope), COLOR is the sRGB tile color.
// UV2.x is 1 for a thatched roof.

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
	if (UV2.x > 0.5) {
		// Reed: fine streaks down the slope and soft bands where the layers overlap.
		float streak = texture(macro_texture, vec2(UV.x * 1.7, UV.y * 0.045)).b;
		float fine = texture(macro_texture, vec2(UV.x * 0.31, UV.y * 0.012)).g;
		float layer = 0.94 + 0.06 * smoothstep(0.0, 0.5, fract(UV.y / 0.45));
		ALBEDO = COLOR.rgb * mix(0.7, 1.15, streak) * mix(0.85, 1.12, fine) * layer * mix(0.85, 1.1, weather);
		ROUGHNESS = 1.0;
		SPECULAR = 0.05;
	}
}
