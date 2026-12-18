shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Pool of light on the ground under a street lamp: a flat square that adds a soft round glow.

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.52);
uniform float power = 0.0;

void fragment() {
	float distance_out = length(UV - 0.5) * 2.0;
	float glow = pow(1.0 - clamp(distance_out, 0.0, 1.0), 2.0);
	// Fades with distance like the fog, so far lamps do not shine through the haze.
	float haze = 1.0 - smoothstep(350.0, 700.0, -VERTEX.z);
	ALBEDO = color * glow * power * haze;
}
