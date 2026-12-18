shader_type sky;
// Sky for the day and night cycle: two colors, a sun, a moon and stars. Driven by daynight/day_night.gd.
// Uses no TIME, so the light from the sky is only worked out again when a value changes.

uniform vec3 top_color : source_color = vec3(0.32, 0.5, 0.74);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.79, 0.85);
uniform vec3 ground_color : source_color = vec3(0.5, 0.56, 0.5);
// Warm band at the horizon on the side of the sun.
uniform vec3 glow_color : source_color = vec3(0.0);
// Direction towards the sun and the moon.
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.97, 0.9);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform vec3 moon_color : source_color = vec3(0.8, 0.86, 1.0);
uniform float moon_power = 0.0;
uniform float star_power = 0.0;
// Turn of the stars around the pole, in radians.
uniform float star_turn = 0.0;

const float SUN_SIZE = 0.024;
const float MOON_SIZE = 0.034;
// The pole star stands in the north, as high as the latitude of Hoogland.
const vec3 POLE = vec3(0.0, 0.79, -0.613);

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 turn(vec3 v, vec3 axis, float angle) {
	return mix(dot(axis, v) * axis, v, cos(angle)) + cross(axis, v) * sin(angle);
}

float stars(vec3 direction) {
	vec3 p = turn(direction, POLE, star_turn) * 110.0;
	vec3 cell = floor(p);
	float chance = hash(cell);
	if (chance < 0.972) {
		return 0.0;
	}
	vec3 offset = vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 13.3)) - 0.5;
	float size = mix(0.1, 0.2, fract(chance * 37.0));
	float spot = 1.0 - smoothstep(0.0, size, length(fract(p) - 0.5 - offset * 0.5));
	return spot * mix(0.35, 1.3, fract(chance * 91.0));
}

void sky() {
	float height = EYEDIR.y;
	float rise = 1.0 - pow(1.0 - clamp(height, 0.0, 1.0), 5.0);
	vec3 color = mix(horizon_color, top_color, rise);
	if (height < 0.0) {
		color = mix(horizon_color, ground_color * horizon_color * 1.3, 1.0 - pow(1.0 + max(height, -1.0), 8.0));
	}
	float to_sun = dot(EYEDIR, sun_direction);
	vec2 flat_sun = normalize(sun_direction.xz + vec2(1e-5, 0.0));
	float side = max(dot(normalize(EYEDIR.xz + vec2(1e-5, 0.0)), flat_sun), 0.0);
	float band = pow(1.0 - abs(height), 6.0);
	color += glow_color * band * (0.25 + 0.75 * side * side * side);

	float above = smoothstep(-0.02, 0.01, height);
	if (!AT_CUBEMAP_PASS) {
		float angle = acos(clamp(to_sun, -1.0, 1.0));
		float disc = 1.0 - smoothstep(SUN_SIZE * 0.85, SUN_SIZE, angle);
		float halo = pow(max(to_sun, 0.0), 300.0) * 0.35 + pow(max(to_sun, 0.0), 24.0) * 0.12;
		color += sun_color * (disc * 6.0 + halo) * above * smoothstep(-0.12, 0.0, sun_direction.y);

		float moon = 0.0;
		if (moon_power > 0.001) {
			float to_moon = dot(EYEDIR, moon_direction);
			moon = 1.0 - smoothstep(MOON_SIZE * 0.9, MOON_SIZE, acos(clamp(to_moon, -1.0, 1.0)));
			// Dark seas, placed on the disc.
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_direction));
			vec3 up = cross(moon_direction, right);
			vec2 at = vec2(dot(EYEDIR, right), dot(EYEDIR, up)) / MOON_SIZE;
			float seas = smoothstep(0.42, 0.25, length(at - vec2(-0.3, 0.3)))
					+ smoothstep(0.3, 0.15, length(at - vec2(0.25, 0.4)))
					+ smoothstep(0.36, 0.2, length(at - vec2(0.2, -0.3)));
			float shade = (1.0 - 0.22 * clamp(seas, 0.0, 1.0)) * mix(1.0, 0.75, dot(at, at));
			float moon_halo = pow(max(to_moon, 0.0), 500.0) * 0.25 + pow(max(to_moon, 0.0), 40.0) * 0.06;
			color = mix(color, moon_color * shade * 1.6, moon * moon_power * above);
			color += moon_color * moon_halo * moon_power * above;
		}
		if (star_power > 0.001 && height > 0.0) {
			color += vec3(0.85, 0.9, 1.0) * stars(EYEDIR) * star_power * smoothstep(0.02, 0.3, height) * (1.0 - moon);
		}
	}
	COLOR = color;
}
