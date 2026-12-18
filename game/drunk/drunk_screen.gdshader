shader_type canvas_item;
// What the player sees after a few glasses: soft blur, a slow sway and a faint second image.

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// Shares of the height of the screen.
uniform float blur = 0.0;
uniform float sway = 0.0;
uniform float double_vision = 0.0;
// Largest turn of the image in radians.
uniform float turn = 0.0;
uniform float phase = 0.0;

vec3 soft(vec2 uv, vec2 step) {
	vec3 sum = texture(screen, uv).rgb * 2.0;
	sum += texture(screen, uv + step).rgb + texture(screen, uv - step).rgb;
	sum += texture(screen, uv + step * vec2(1.0, -1.0)).rgb + texture(screen, uv - step * vec2(1.0, -1.0)).rgb;
	sum += texture(screen, uv + step * vec2(1.6, 0.0)).rgb + texture(screen, uv - step * vec2(1.6, 0.0)).rgb;
	sum += texture(screen, uv + step * vec2(0.0, 1.6)).rgb + texture(screen, uv - step * vec2(0.0, 1.6)).rgb;
	return sum / 10.0;
}

void fragment() {
	// Width of one unit of height.
	float narrow = SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	vec2 uv = SCREEN_UV - 0.5;
	uv.x /= narrow;
	float angle = turn * sin(phase * 0.9);
	uv = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * uv;
	// A little closer, so the edge of the image never shows.
	uv *= 1.0 - 2.0 * sway - turn;
	uv += vec2(sin(phase * 0.6), 0.6 * cos(phase * 0.47)) * sway;
	uv.x *= narrow;
	uv += 0.5;
	vec2 step = vec2(blur * narrow, blur);
	vec3 color = soft(uv, step);
	if (double_vision > 0.0) {
		vec2 aside = vec2(double_vision * narrow * (0.7 + 0.3 * sin(phase * 0.8)), 0.0);
		color = mix(color, soft(uv + aside, step), 0.35);
	}
	COLOR = vec4(color, 1.0);
}
