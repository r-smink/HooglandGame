shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.8, 0.2, 1.0);

void fragment() {
	float height = 1.0 - UV.y;
	float pulse = 0.8 + 0.2 * sin(TIME * 3.0);
	ALBEDO = color.rgb;
	ALPHA = pow(1.0 - clamp(height, 0.0, 1.0), 2.5) * 0.6 * pulse;
}
