shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Opaque water: cheap, dark when seen from above and reflecting the sky at low angles.

uniform sampler2D ripple_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.15, 0.2, 0.17);
uniform vec3 sky_color : source_color = vec3(0.45, 0.56, 0.65);
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.16;
uniform float flow_speed = 0.35;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_position.xz;
	vec2 drift = vec2(0.8, 0.6) * TIME * flow_speed;
	vec2 waves = texture(ripple_texture, (at + drift) / 5.3).rg
			+ texture(ripple_texture, (at.yx - drift * 0.7) / 8.9).rg - 1.0;
	// Calm down in the distance, where ripples would flicker.
	float distance_fade = 1.0 / (1.0 + length(VERTEX) * 0.02);
	vec3 normal = normalize(vec3(waves.x, 1.0 / max(ripple_strength * distance_fade, 0.01), waves.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - facing, 4.0);
	ALBEDO = mix(deep_color, sky_color, fresnel * 0.55);
	ROUGHNESS = 0.12;
	SPECULAR = 0.3;
}
