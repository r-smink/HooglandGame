shader_type spatial;
// One material for all people. Vertex alpha times 16 selects whose color a vertex gets:
// a slot of this person, or 16 for the vertex color itself. Vertex rgb shades the slot color.

instance uniform vec3 skin = vec3(0.79, 0.55, 0.38);
instance uniform vec3 hair = vec3(0.35, 0.25, 0.17);
instance uniform vec3 top = vec3(0.3, 0.45, 0.6);
instance uniform vec3 bottom = vec3(0.2, 0.28, 0.4);
instance uniform vec3 shoes = vec3(0.3, 0.2, 0.15);
instance uniform vec3 hat = vec3(0.2, 0.3, 0.4);
// 0 plain, 1 plaid, 2 stripes. Only for the top.
instance uniform int pattern = 0;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// Anti-aliased line of a width around a center, in pattern units. soft is the size of a pixel.
float line(float at, float center, float width, float soft) {
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + soft, abs(at - center));
}

vec3 weave(vec3 color, vec2 uv) {
	if (pattern == 1) {
		vec2 scaled = uv / 0.08;
		vec2 cell = fract(scaled);
		vec2 soft = fwidth(scaled) + 0.001;
		float detail = 1.0 - smoothstep(0.15, 0.5, max(soft.x, soft.y));
		float dark = line(cell.x, 0.3, 0.34, soft.x) * 0.30 + line(cell.y, 0.3, 0.34, soft.y) * 0.30;
		float light = max(line(cell.x, 0.8, 0.05, soft.x), line(cell.y, 0.8, 0.05, soft.y)) * 0.35;
		return mix(color * 0.8, mix(color * (1.0 - dark), vec3(0.95), light), detail);
	}
	if (pattern == 2) {
		float at = uv.y / 0.075;
		float soft = fwidth(at) + 0.001;
		float detail = 1.0 - smoothstep(0.2, 0.6, soft);
		return mix(mix(color, vec3(0.93), 0.4), mix(color, vec3(0.93), line(fract(at), 0.5, 0.4, soft)), detail);
	}
	return color;
}

void fragment() {
	int slot = int(round(COLOR.a * 16.0));
	vec3 color = vec3(1.0);
	if (slot == 1) {
		// A little deeper, or the sun washes faces out.
		color = skin * vec3(0.96, 0.90, 0.86);
	} else if (slot == 2) {
		color = hair;
	} else if (slot == 3) {
		color = weave(top, UV);
	} else if (slot == 4) {
		color = bottom;
	} else if (slot == 5) {
		color = shoes;
	} else if (slot == 6) {
		color = hat;
	}
	ALBEDO = to_linear(color * COLOR.rgb);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
