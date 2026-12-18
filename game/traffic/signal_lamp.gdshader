shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A lamp of a traffic light. The color comes per copy, alpha 1 is on.

uniform float energy = 2.6;

void fragment() {
	ALBEDO = COLOR.rgb * mix(1.0, energy, COLOR.a);
}
