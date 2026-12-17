shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Floors and brick walls of homes. Textured from the position inside the home, so planks run along the walls.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_size = 1.2;
uniform float brightness = 1.0;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.6;

varying vec3 home_position;
varying vec3 home_normal;

void vertex() {
	home_position = VERTEX;
	home_normal = NORMAL;
}

void fragment() {
	vec2 at = home_position.xz;
	if (abs(home_normal.y) < 0.5) {
		at = vec2(abs(home_normal.x) > abs(home_normal.z) ? home_position.z : home_position.x, -home_position.y);
	}
	ALBEDO = min(texture(albedo_texture, at / tile_size).rgb * brightness, vec3(0.95)) * COLOR.rgb;
	ROUGHNESS = surface_roughness;
	SPECULAR = 0.3;
}
