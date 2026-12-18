shader_type spatial;
// The glossy surface of the tractor. What left the factory in red takes the paint, the rest keeps its own color.

uniform vec3 paint : source_color = vec3(0.66, 0.12, 0.09);

const vec3 FACTORY_RED = vec3(0.66, 0.12, 0.09);

varying float is_painted;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	is_painted = step(distance(COLOR.rgb, FACTORY_RED), 0.06);
}

void fragment() {
	ALBEDO = mix(to_linear(COLOR.rgb), paint, step(0.5, is_painted));
	METALLIC = 0.2;
	ROUGHNESS = 0.22;
}
