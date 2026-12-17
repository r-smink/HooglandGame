shader_type spatial;
// One material for all props. Vertex rgb is the color, vertex alpha how much it shines like metal.

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	ALBEDO = to_linear(COLOR.rgb);
	METALLIC = COLOR.a * 0.65;
	ROUGHNESS = mix(0.8, 0.3, COLOR.a);
	SPECULAR = 0.4;
}
