shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Walls of buildings. UV is (meters along the wall, height), UV2 is (wall width, eave height).
// COLOR.rgb is the sRGB brick color, COLOR.a the kind: 0 plain, 0.5 industrial, 1 house or flat.

uniform sampler2D brick_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brick_tile_size = 2.0;
uniform float storey_height = 2.8;
// Preferred distance between windows in meters.
uniform float window_spacing = 2.5;
uniform vec3 frame_color : source_color = vec3(0.82, 0.82, 0.79);
uniform vec3 glass_color : source_color = vec3(0.09, 0.115, 0.13);
// Share of windows that glow, for the day and night cycle.
uniform float lit_share : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lit_color : source_color = vec3(1.0, 0.78, 0.45);
// A few windows have the cold light of a screen.
uniform vec3 lit_color_cold : source_color = vec3(0.6, 0.75, 1.0);
uniform float lit_power = 1.25;

varying flat vec4 wall_color;
varying flat vec2 wall_size;
varying flat float wall_seed;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Antialiased box: 1 inside, 0 outside. p is relative to the center.
float box(vec2 p, vec2 half_size, vec2 pixel) {
	vec2 inside = clamp((half_size - abs(p)) / pixel + 0.5, 0.0, 1.0);
	return inside.x * inside.y;
}

void vertex() {
	wall_color = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	wall_size = UV2;
	vec3 at = floor(MODEL_MATRIX[3].xyz) * 0.01;
	wall_seed = hash(vec2(UV2.x * 7.31 + at.x, UV2.y * 3.17 + at.z + COLOR.g * 41.0)) * 97.0;
}

void fragment() {
	vec2 pixel = max(fwidth(UV), vec2(1e-4));
	vec3 brick = texture(brick_texture, vec2(UV.x, -UV.y) / brick_tile_size).rgb;
	vec3 color = wall_color.rgb * brick * 1.6;
	float rough = 0.93;
	float specular = 0.2;
	vec3 glow = vec3(0.0);
	float width = wall_size.x;
	float eave = wall_size.y;

	if (wall_color.a > 0.75) {
		// Darker foot of the wall and a light gutter line under the eave.
		color *= mix(0.62, 1.0, smoothstep(0.28 - pixel.y, 0.28 + pixel.y, UV.y));
		float columns = floor((width - 0.5) / window_spacing + 0.35);
		float storeys = floor(eave / storey_height + 0.3);
		if (columns >= 1.0 && storeys >= 1.0) {
			float cell = width / columns;
			float level = min(eave / storeys, 3.4);
			float column = clamp(floor(UV.x / cell), 0.0, columns - 1.0);
			float storey = floor(UV.y / level);
			vec2 local = vec2(UV.x - (column + 0.5) * cell, UV.y - storey * level);
			float fade = 1.0 - smoothstep(0.2, 0.7, max(pixel.x / cell, pixel.y / level));

			float is_ground = step(UV.y, level);
			float door_column = width > 14.0 ? floor(columns * 0.5) : (wall_seed > 48.0 ? 0.0 : columns - 1.0);
			bool is_door = storey == 0.0 && column == door_column && width > 3.4 && columns >= 2.0;
			// Living rooms have wider windows than bedrooms.
			float half_width = min(cell * (is_ground > 0.5 ? 0.38 : 0.31), is_ground > 0.5 ? 1.15 : 0.8);
			vec2 center = vec2(0.0, 1.55);
			vec2 half_size = vec2(half_width, 0.72);
			if (is_door) {
				center.y = 1.1;
				half_size = vec2(width > 14.0 ? min(cell * 0.4, 1.0) : 0.5, 1.1);
			}
			float exists = step(storey, storeys - 1.0);
			vec2 p = local - center;
			float outer = box(p, half_size + 0.07, pixel) * exists;
			float inner = box(p, half_size, pixel) * exists;
			float lintel = box(p - vec2(0.0, half_size.y + 0.15), vec2(half_size.x + 0.15, 0.08), pixel) * exists;
			float sill = box(p + vec2(0.0, half_size.y + 0.1), vec2(half_size.x + 0.12, 0.04), pixel) * exists;
			float chance = hash(vec2(column * 3.1 + wall_seed, storey * 7.7 + wall_seed * 0.37));
			float coverage_share = 2.0 * half_size.x * 1.5 / (cell * level) * exists;

			vec3 pane = glass_color * mix(0.55, 1.5, chance);
			// Curtains or blinds behind some windows.
			float curtain = step(0.78, chance) * step(half_size.x * (0.35 + 0.5 * fract(chance * 9.0)), abs(p.x));
			pane = mix(pane, vec3(0.34, 0.32, 0.28), curtain * 0.7);
			float is_glass = 1.0;
			if (is_door && width <= 14.0) {
				float tone = fract(wall_seed * 0.71);
				vec3 paint = tone < 0.3 ? vec3(0.02, 0.07, 0.045) : tone < 0.55 ? vec3(0.03, 0.05, 0.11)
						: tone < 0.75 ? vec3(0.2, 0.025, 0.02) : vec3(0.5, 0.5, 0.47);
				is_glass = box(p - vec2(0.0, 0.55), vec2(0.28, 0.28), pixel);
				pane = mix(paint, pane, is_glass);
			} else {
				// One upright bar, off center in wide windows.
				float bar_at = half_size.x > 0.85 ? half_size.x * 0.35 : 0.0;
				float bar = box(p - vec2(bar_at, 0.0), vec2(0.035, half_size.y), pixel);
				pane = mix(pane, frame_color, bar);
				is_glass = 1.0 - bar;
			}
			color = mix(color, color * 0.72, lintel * fade);
			color = mix(color, vec3(0.33, 0.33, 0.32), sill * fade * (is_door ? 0.0 : 1.0));
			color = mix(color, frame_color, outer * fade);
			color = mix(color, pane, inner * fade);
			float glass = inner * is_glass * fade;
			rough = mix(rough, 0.12, glass);
			specular = mix(specular, 0.45, glass);
			// Every window has its own moment to switch on, so the pattern is the same every night.
			float is_lit = step(fract(chance * 17.0) + 0.0001, lit_share);
			vec3 lamp_light = mix(lit_color, lit_color_cold, step(0.86, fract(chance * 29.0)));
			glow = lamp_light * lit_power * mix(0.55, 1.0, fract(chance * 53.0)) * glass * is_lit;
			// Far away the lit windows of a wall blend into a soft glow.
			glow = mix(lit_color * lit_power * lit_share * coverage_share, glow, fade);
			// Far away the windows become an even tone.
			float coverage = coverage_share;
			color = mix(color, mix(color, glass_color * 1.6, coverage), 1.0 - fade);
		}
	} else if (wall_color.a > 0.25) {
		// Industrial: metal panels, a window strip and loading doors.
		float panel = abs(fract(UV.x + 0.5) - 0.5);
		float line_fade = 1.0 - smoothstep(0.15, 0.5, pixel.x);
		float seam = (1.0 - smoothstep(0.015, 0.03 + pixel.x, panel)) * line_fade;
		color = wall_color.rgb * 1.15 * (1.0 - 0.35 * seam);
		rough = 0.6;
		color *= mix(0.6, 1.0, smoothstep(0.5 - pixel.y, 0.5 + pixel.y, UV.y));
		float strip_center = min(eave - 1.0, 3.9);
		if (width > 6.0 && eave > 3.6) {
			float strip = box(vec2(UV.x - width * 0.5, UV.y - strip_center), vec2(width * 0.5 - 1.0, 0.45), pixel);
			float mullion = (1.0 - smoothstep(0.03, 0.05 + pixel.x, abs(fract(UV.x / 1.5) - 0.5) * 1.5)) * line_fade;
			color = mix(color, mix(glass_color, vec3(0.25), mullion), strip);
			rough = mix(rough, 0.15, strip * (1.0 - mullion));
			specular = mix(specular, 0.6, strip);
			float bay = floor(UV.x / 12.0);
			vec2 door = vec2(UV.x - (bay + 0.5) * 12.0, UV.y - 1.4);
			float has_door = step(0.45, hash(vec2(bay, wall_seed))) * step((bay + 1.0) * 12.0, width)
					* step(3.6, strip_center);
			float gate = box(door, vec2(1.8, 1.4), pixel) * has_door;
			float slat = 0.85 + 0.15 * smoothstep(0.0, 0.2, fract(UV.y / 0.35)) * (1.0 - smoothstep(0.1, 0.3, pixel.y));
			color = mix(color, vec3(0.42, 0.43, 0.44) * slat, gate);
		}
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = specular;
	EMISSION = glow;
}
