shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// The glow around the lamp that is on. Only seen from the front, and it keeps its size on the screen far away,
// so a driver can read the light from a distance.

uniform float energy = 1.5;
uniform float keep_size_from = 22.0;
uniform float largest = 4.0;

varying float facing;

void vertex() {
	vec3 middle = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 front = normalize((MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
	vec3 to_camera = CAMERA_POSITION_WORLD - middle;
	facing = dot(front, normalize(to_camera));
	VERTEX.xy *= clamp(length(to_camera) / keep_size_from, 1.0, largest);
}

void fragment() {
	float edge = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = COLOR.rgb * energy;
	ALPHA = clamp(edge * edge * 1.5, 0.0, 1.0) * smoothstep(0.05, 0.35, facing);
}
