shader_type canvas_item;
// Soft red edge around the screen.

uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float edge = smoothstep(0.6, 1.4, length(UV * 2.0 - 1.0));
	COLOR = vec4(0.72, 0.05, 0.03, edge * strength);
}
