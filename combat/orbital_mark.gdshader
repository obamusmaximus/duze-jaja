// The orbital strike's mark on the ground (`OrbitalStrikeView`), on a flat quad `radius` metres out from the spot.
// `fire` 0 (the telegraph): a broken, glitching ring that closes in, with corner ticks and a cross. `fire` 1: a
// burst disc that flares and fades. Additive and unshaded: an effect (`docs/style_guide.md`).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 body_color : source_color = vec4(0.0, 0.85, 1.0, 1.0);
uniform vec4 split_color : source_color = vec4(0.6, 0.2, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float fire = 0.0;
uniform float progress = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0; // -1 to 1 across the quad: 1 is the strike's radius times the quad's margin.
	float tick = floor(TIME * 16.0) + seed * 13.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	vec3 colour;
	if (fire > 0.5) {
		float ring_r = mix(0.4, 1.0, smoothstep(0.0, 0.5, progress));
		float ring = 1.0 - smoothstep(0.0, 0.05, abs(r - ring_r));
		float disc = (1.0 - smoothstep(0.0, 0.55, r)) * (1.0 - smoothstep(0.0, 0.6, progress));
		float blocks = step(0.3, hash(vec2(floor(p.x * 8.0), floor(p.y * 8.0) + tick)));
		float fade = 1.0 - smoothstep(0.3, 1.0, progress);
		colour = (core_color.rgb * disc * 1.5 + body_color.rgb * ring * blocks + split_color.rgb * disc * 0.5 * blocks)
			* fade;
	} else {
		// The ring closes from the edge to the strike's radius, broken into segments that glitch out.
		float ring_r = mix(1.0, 0.8, progress);
		float segment = floor((angle + 3.14159) / 6.28318 * 24.0);
		float on = step(0.3, hash(vec2(segment, tick)));
		float jitter = (hash(vec2(segment, tick + 7.0)) - 0.5) * 0.04;
		float ring = (1.0 - smoothstep(0.0, 0.025, abs(r - ring_r - jitter))) * on;
		float gap = step(0.25, fract(segment * 0.5));
		// Ticks at the four corners of a box round it, and a cross in the middle.
		vec2 a = abs(p);
		float corner = step(0.9, max(a.x, a.y)) * step(max(a.x, a.y), 0.94) * step(0.75, min(a.x, a.y));
		float mid = (step(a.x, 0.012) + step(a.y, 0.012)) * step(r, 0.18);
		float pulse = 0.6 + 0.4 * step(0.5, fract(TIME * mix(2.0, 9.0, progress)));
		colour = (body_color.rgb * ring * gap + split_color.rgb * corner + core_color.rgb * mid) * pulse
			* (0.5 + 0.5 * progress);
	}
	ALBEDO = colour * intensity;
}
