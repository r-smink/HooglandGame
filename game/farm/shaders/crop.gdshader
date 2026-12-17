shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Plants of one cell of a field. Vertex: UV is the foot of the plant, COLOR its sRGB color.
// The growth texture has one texel per cell: 0 is cut, 1 is fully grown.

uniform sampler2D growth : hint_default_white, filter_nearest, repeat_disable;
// Corner of the field, and the size in meters along both sides.
uniform vec4 grid = vec4(0.0, 0.0, 1.0, 1.0);
// Cosine and sine of the rotation of the field.
uniform vec2 grid_axis = vec2(1.0, 0.0);
// Plants are drawn between these distances to the camera.
uniform float draw_begin = 0.0;
uniform float draw_end = 30.0;
// What is left after cutting, as part of the full height.
uniform float stubble : hint_range(0.0, 1.0) = 0.06;
uniform vec3 stubble_color : source_color = vec3(0.6, 0.5, 0.3);
uniform float plant_height = 2.0;
uniform float sway = 0.05;
// The sheet between the plants, not wanted in shadows.
uniform bool has_sheet = true;
// Plants this close to the camera are laid flat, so they do not cover the screen.
uniform float clear_radius = 1.3;

varying vec3 tone;

float hash(vec2 p) {
	return fract(sin(dot(floor(p * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 cell = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec2 offset = cell.xz - grid.xy;
	vec2 local = vec2(offset.x * grid_axis.x - offset.y * grid_axis.y, offset.x * grid_axis.y + offset.y * grid_axis.x);
	float grown = textureLod(growth, local / grid.zw, 0.0).r;
	float size = max(grown, stubble);

	float noise = hash(cell.xz);
	float far = distance(eye.xz, cell.xz) + noise * 6.0;
	vec3 foot = (MODEL_MATRIX * vec4(UV.x, 0.0, UV.y, 1.0)).xyz;
	if (far < draw_begin || far >= draw_end) {
		size = 0.0;
	} else if (distance(eye.xz, foot.xz) < clear_radius && eye.y < plant_height + 1.5) {
		size = min(size, 0.05);
	}

	// The sheet below the plants disappears with the crop.
	if (UV == vec2(0.0) && (!has_sheet || grown < 0.3)) {
		size = 0.0;
	}

	float bend = VERTEX.y * VERTEX.y / plant_height * sway;
	float wind = sin(TIME * 1.7 + foot.x * 0.35 + foot.z * 0.2) + 0.5 * sin(TIME * 4.1 + foot.z * 2.3);
	VERTEX.x += wind * bend;
	VERTEX.y *= size;
	if (size == 0.0) {
		VERTEX = vec3(0.0);
	}
	// Light from above on all leaves, otherwise a field looks like noise.
	NORMAL = normalize(vec3(NORMAL.x * 0.5, 1.0, NORMAL.z * 0.5));
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	tone = mix(stubble_color, color, smoothstep(stubble, 0.4, grown)) * (UV == vec2(0.0) ? 1.0 : 0.88 + hash(foot.xz * 3.0) * 0.24);
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
