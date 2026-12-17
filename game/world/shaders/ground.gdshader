shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Ground and simple walls, textured from the world position so meshes need no uv.
// Faces steeper than 60 degrees are projected from the side.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_texture : filter_linear_mipmap, repeat_enable;
// Size of one texture repeat in meters.
uniform float tile_size = 2.0;
uniform vec3 tint : source_color = vec3(1.0);
// Color that large patches shift towards.
uniform vec3 macro_tint : source_color = vec3(0.8);
uniform float macro_strength : hint_range(0.0, 1.0) = 0.4;
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.95;
uniform float surface_specular : hint_range(0.0, 1.0) = 0.25;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec2 at = world_position.xz;
	if (abs(world_normal.y) < 0.5) {
		vec2 side = normalize(vec2(-world_normal.z, world_normal.x) + vec2(1e-5, 0.0));
		at = vec2(dot(world_position.xz, side), -world_position.y);
	}
	vec3 color = texture(albedo_texture, at / tile_size).rgb * tint;
	float patches = texture(macro_texture, world_position.xz / 173.0).r * 0.6
			+ texture(macro_texture, world_position.zx / 41.0).g * 0.4;
	float amount = smoothstep(0.3, 0.7, patches) * macro_strength;
	ALBEDO = color * mix(vec3(1.0), macro_tint, amount);
	ROUGHNESS = surface_roughness;
	SPECULAR = surface_specular;
}
