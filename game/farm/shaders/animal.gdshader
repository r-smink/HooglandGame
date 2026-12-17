shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Farm animals in a MultiMesh. Vertex: COLOR is the sRGB color, its alpha the share of the coat color.
// UV is the joint of the part (z, y), UV2.x the part: 0 body, 1 head, 2 to 5 legs, 6 tail.
// INSTANCE_CUSTOM: angle of the neck, phase of the walk, size of the steps, coat number.

uniform vec3 coat_a : source_color = vec3(0.03, 0.03, 0.035);
uniform vec3 coat_b : source_color = vec3(0.36, 0.13, 0.05);
// Size of the white patches. 0 gives a plain coat.
uniform float patches : hint_range(0.0, 1.0) = 0.5;

varying vec3 spot;
varying flat vec3 coat;
varying flat float number;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	spot = VERTEX;
	number = INSTANCE_CUSTOM.w;
	coat = number < 1.0 ? coat_a : coat_b;
	int part = int(UV2.x + 0.5);
	float angle = 0.0;
	if (part == 1) {
		angle = INSTANCE_CUSTOM.x;
	} else if (part >= 2 && part <= 5) {
		float side = (part == 2 || part == 5) ? 0.0 : PI;
		angle = sin(INSTANCE_CUSTOM.y + side) * 0.5 * INSTANCE_CUSTOM.z;
	} else if (part == 6) {
		angle = 0.12 * sin(TIME * 1.3 + number * 40.0);
	}
	vec2 joint = vec2(UV.x, UV.y);
	float c = cos(angle);
	float s = sin(angle);
	vec2 arm = VERTEX.zy - joint;
	VERTEX.zy = joint + vec2(arm.x * c + arm.y * s, arm.y * c - arm.x * s);
	NORMAL.zy = vec2(NORMAL.z * c + NORMAL.y * s, NORMAL.y * c - NORMAL.z * s);
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	float plain = 1.0;
	if (patches > 0.0) {
		float value = noise(spot * vec3(1.9, 1.7, 1.7) + fract(number) * 91.0);
		plain = smoothstep(-0.015, 0.015, value - patches);
	}
	ALBEDO = mix(color, coat, COLOR.a * plain);
	ROUGHNESS = 0.9;
}
