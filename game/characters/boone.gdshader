shader_type spatial;
// One material for the whole character. Color comes from the vertices.
// Vertex alpha selects the look: 1.0 plain, 0.5 plaid shirt, 0.0 mirror lens.

uniform float plaid_size = 0.072;
uniform vec3 plaid_band : source_color = vec3(0.60, 0.17, 0.16);
uniform vec3 plaid_dark : source_color = vec3(0.25, 0.07, 0.08);
uniform vec3 plaid_light : source_color = vec3(0.92, 0.56, 0.50);

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// Anti-aliased line of a width around a center, both in pattern units.
float line(float at, float center, float width) {
	float soft = fwidth(at) + 0.001;
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + soft, abs(at - center));
}

void fragment() {
	vec3 color = to_linear(COLOR.rgb);
	float roughness = 0.85;
	if (COLOR.a < 0.25) {
		roughness = 0.12;
		EMISSION = color * 0.35;
	} else if (COLOR.a < 0.75) {
		vec2 scaled = UV / plaid_size;
		vec2 cell = fract(scaled);
		float detail = 1.0 - smoothstep(0.15, 0.5, max(fwidth(scaled.x), fwidth(scaled.y)));
		vec3 pattern = mix(color, plaid_band, line(cell.x, 0.22, 0.28) * 0.8);
		pattern = mix(pattern, plaid_band, line(cell.y, 0.22, 0.28) * 0.8);
		pattern = mix(pattern, plaid_light, line(cell.y, 0.88, 0.03) * 0.7);
		pattern = mix(pattern, plaid_dark, line(cell.x, 0.60, 0.055) * 0.85);
		pattern = mix(pattern, plaid_dark, line(cell.y, 0.55, 0.055) * 0.85);
		color = mix(mix(color, plaid_band, 0.4), pattern, detail);
	}
	ALBEDO = color;
	ROUGHNESS = roughness;
	SPECULAR = COLOR.a < 0.25 ? 0.7 : 0.25;
}
