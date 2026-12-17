shader_type canvas_item;
// Round, rotating cut-out of the world map.

uniform sampler2D map_texture : source_color, filter_linear_mipmap, repeat_disable;
// Center of the view in map coordinates, 0 to 1.
uniform vec2 center = vec2(0.5);
// Size of the map image in meters.
uniform vec2 map_size = vec2(1000.0);
uniform float view_radius = 120.0;
uniform float angle = 0.0;
uniform vec4 outside_color : source_color = vec4(0.1, 0.13, 0.12, 1.0);
uniform vec4 border_color : source_color = vec4(0.02, 0.03, 0.03, 1.0);
uniform float border_width = 0.035;

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float distance_to_center = length(offset);
	float edge = fwidth(distance_to_center);
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 map_uv = center + turn * offset * view_radius / map_size;
	// Sampled first, because texture() needs derivatives without branches.
	vec3 color = texture(map_texture, map_uv).rgb;
	bool is_inside = all(greaterThanEqual(map_uv, vec2(0.0))) && all(lessThanEqual(map_uv, vec2(1.0)));
	color = is_inside ? color : outside_color.rgb;
	color = mix(color, border_color.rgb, smoothstep(1.0 - border_width - edge, 1.0 - border_width, distance_to_center));
	COLOR = vec4(color, 0.94 * (1.0 - smoothstep(1.0 - edge, 1.0, distance_to_center)));
}
