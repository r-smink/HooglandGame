shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// A whole field from far away: a block with the color and texture of the crop.

uniform sampler2D growth : hint_default_white, filter_nearest, repeat_disable;
uniform sampler2D macro_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 grid = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 grid_axis = vec2(1.0, 0.0);
uniform float draw_begin = 100.0;
uniform float plant_height = 2.0;
uniform vec3 top_color : source_color = vec3(0.4, 0.5, 0.2);
uniform vec3 side_color : source_color = vec3(0.15, 0.25, 0.08);

varying vec3 at;
varying vec3 face;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = NORMAL;
}

void fragment() {
	vec2 offset = at.xz - grid.xy;
	vec2 local = vec2(offset.x * grid_axis.x - offset.y * grid_axis.y, offset.x * grid_axis.y + offset.y * grid_axis.x);
	// Sides lie exactly between two cells, so look just inside.
	float grown = textureLod(growth, (local - face.xz * 0.1) / grid.zw, 0.0).r;
	float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	if (grown < 0.5 || distance(CAMERA_POSITION_WORLD.xz, at.xz) < draw_begin + grain * 6.0) {
		discard;
	}
	float patches = texture(macro_texture, at.xz / 61.0).r;
	float fine = texture(macro_texture, vec2(local.x / 9.0, local.y / 3.0)).g;
	if (face.y > 0.5) {
		ALBEDO = top_color * (0.72 + patches * 0.3 + fine * 0.25);
	} else {
		float up = clamp(at.y / plant_height, 0.0, 1.0);
		float stalks = texture(macro_texture, vec2((local.x + local.y) / 5.0, at.y / 14.0)).g;
		ALBEDO = mix(side_color, top_color, up * up * 0.8) * (0.6 + stalks * 0.8);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
