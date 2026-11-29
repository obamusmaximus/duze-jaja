// The orbital strike's column from the sky (`OrbitalStrikeView`): a quad turned about the world's up axis to face
// the camera, `width` wide and `height` tall, its foot at the node. Glitchy and digital: rows of blocks shoved
// sideways on a stepped clock, a violet split at the edges, scanlines running down and dropped blocks.
// `charge` (the telegraph): a thin, flickering, dashed guide line. `fire`: the full ray, fading over `fade`.
// Additive and unshaded: an effect (`docs/style_guide.md`).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 body_color : source_color = vec4(0.0, 0.85, 1.0, 1.0);
uniform vec4 split_color : source_color = vec4(0.6, 0.2, 1.0, 1.0);
uniform float width = 3.0;
uniform float height = 400.0;
uniform float intensity = 1.0;
// 0: the telegraph guide line, 1: the ray.
uniform float fire = 0.0;
// 0 to 1 through the current phase.
uniform float progress = 0.0;
uniform float seed = 0.0;

varying float metres_up;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 to_eye = eye - foot;
	to_eye.y = 0.0;
	vec3 right = length(to_eye) > 0.001 ? normalize(cross(vec3(0.0, 1.0, 0.0), to_eye)) : vec3(1.0, 0.0, 0.0);
	metres_up = (VERTEX.y + 0.5) * height;
	vec3 world = foot + right * VERTEX.x * width + vec3(0.0, metres_up, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(cross(right, vec3(0.0, 1.0, 0.0)), 0.0)).xyz;
}

void fragment() {
	float tick = floor(TIME * 20.0) + seed * 17.0;
	// Rows of blocks a few metres tall, shoved sideways on some ticks.
	float row = floor(metres_up / mix(2.5, 6.0, hash(vec2(seed, tick))));
	float roll = hash(vec2(row, tick));
	float shove = roll > 0.72 ? (hash(vec2(row * 1.7, tick + 3.0)) - 0.5) * 0.7 : 0.0;
	float x = (UV.x - 0.5) + shove * mix(0.4, 1.0, fire);
	float dropped = step(0.1 + 0.15 * (1.0 - fire), hash(vec2(row * 3.1, tick * 0.7)));
	float scan = 0.7 + 0.3 * step(0.5, fract(metres_up * 0.6 + TIME * 30.0));
	float top_fade = 1.0 - smoothstep(0.55, 1.0, metres_up / height);
	vec3 colour;
	if (fire > 0.5) {
		float core = 1.0 - smoothstep(0.03, 0.12, abs(x));
		float body = 1.0 - smoothstep(0.18, 0.42, abs(x));
		float split = (1.0 - smoothstep(0.0, 0.08, abs(abs(x + 0.04 * sign(roll - 0.5)) - 0.36))) * step(0.4, roll);
		// Opens fast, holds, then thins out and fades.
		float open = smoothstep(0.0, 0.08, progress);
		float fade = 1.0 - smoothstep(0.35, 1.0, progress);
		float thin = mix(1.0, 0.35, smoothstep(0.3, 1.0, progress));
		core *= step(abs(x), 0.5 * thin + 0.12);
		body *= step(abs(x), 0.5 * thin);
		colour = (core_color.rgb * core * 2.0 + body_color.rgb * body + split_color.rgb * split * 1.5)
			* open * fade * scan * mix(0.55, 1.0, dropped);
	} else {
		// A thin dashed guide that flickers harder as the strike comes due.
		float line = 1.0 - smoothstep(0.02, 0.06, abs(x));
		float dash = step(0.35, fract(metres_up * 0.08 - TIME * 3.0));
		float flicker = step(0.25 * (1.0 - progress), hash(vec2(tick, seed)));
		colour = mix(split_color.rgb, body_color.rgb, progress) * line * dash * flicker * dropped * (0.3 + 0.7 * progress);
	}
	ALBEDO = colour * intensity * top_fade;
}
