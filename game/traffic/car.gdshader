shader_type spatial;
// One material for all cars. Vertex rgb is the color, vertex alpha the kind of surface:
// 1 paint, 0.8 metal, 0.6 dark glass, 0.4 matte, 0.2 lamp.
// UV is the height and z of a wheel, UV2 the part (1 rear wheel, 2 front wheel, 3 driver) and the x of a wheel.

// Paint color. With alpha 0 the color comes from the MultiMesh.
instance uniform vec4 paint = vec4(0.0);
// Turn of the wheels, steering angle, 1 with a driver, 1 when braking.
instance uniform vec4 motion = vec4(0.0);
// 0 by day, 1 at night: the lamps of cars with a driver are on.
uniform float night = 0.0;

varying flat vec3 paint_color;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	paint_color = to_linear(paint.a > 0.0 ? paint.rgb : INSTANCE_CUSTOM.rgb);
	if (UV2.x > 2.5) {
		VERTEX = mix(vec3(0.0, 0.5, 0.0), VERTEX, motion.z);
	} else if (UV2.x > 0.5) {
		vec3 axle = vec3(UV2.y, UV.x, UV.y);
		float c = cos(motion.x);
		float s = sin(motion.x);
		mat3 turn = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
		if (UV2.x > 1.5) {
			float a = cos(motion.y);
			float b = sin(motion.y);
			turn = mat3(vec3(a, 0.0, -b), vec3(0.0, 1.0, 0.0), vec3(b, 0.0, a)) * turn;
		}
		VERTEX = axle + turn * (VERTEX - axle);
		NORMAL = turn * NORMAL;
	}
}

void fragment() {
	float kind = COLOR.a;
	ALBEDO = to_linear(COLOR.rgb);
	ROUGHNESS = 0.85;
	if (kind > 0.9) {
		ALBEDO = paint_color;
		METALLIC = 0.25;
		ROUGHNESS = 0.35;
	} else if (kind > 0.7) {
		METALLIC = 0.6;
		ROUGHNESS = 0.4;
	} else if (kind > 0.5) {
		METALLIC = 0.4;
		ROUGHNESS = 0.12;
	} else if (kind < 0.3) {
		// The red lamps at the back shine when the car brakes.
		float is_red = step(COLOR.g + 0.3, COLOR.r);
		EMISSION = ALBEDO * (mix(0.5, 0.35 + motion.w * 2.5, is_red) + night * motion.z * mix(4.0, 1.2, is_red));
		ROUGHNESS = 0.3;
	}
}
