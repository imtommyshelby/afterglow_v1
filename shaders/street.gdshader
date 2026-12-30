shader_type spatial;
// Wet asphalt, painted lines, pavements and puddles for the whole endless street grid, worked out from the position.
#include "res://shaders/city.gdshaderinc"
#include "res://shaders/music.gdshaderinc"
uniform sampler2D reflection_texture : source_color, filter_linear, repeat_disable;
uniform float mirror = 1.0;
uniform sampler2D asphalt_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_map : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float built = 1.0; // 0 = an open square without buildings
uniform float level = 0.0; // height the mirror picture belongs to
uniform vec2 offset = vec2(-22.0, -31.0);
varying vec3 at;
varying vec3 facing;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
float half_width(float k) { return mod(k, 3.0) < 0.5 ? 13.0 : 6.0; }
float band(float d, float w, float soft) { return 1.0 - smoothstep(w - soft, w + soft, abs(d)); }
void fragment() {
	vec2 g = (at.xz - offset) / 80.0;
	vec2 k = floor(g + 0.5);
	vec2 d = (g - k) * 80.0;                       // metres from the nearest road centres
	vec2 w = vec2(half_width(k.x), half_width(k.y));
	vec2 edge = abs(d) - w;                        // negative = on that road
	bool on_x = edge.x < 0.0;                      // road running north-south
	bool on_z = edge.y < 0.0;
	bool road = (on_x || on_z) && at.y < 0.06;
	float fine = texture(noise_map, at.xz * 0.21).r;
	float grain = texture(noise_map, at.xz * 1.7).r;
	float wide = texture(noise_map, at.xz * 0.017).r;
	float puddle = smoothstep(0.50, 0.62, wide * 0.65 + texture(noise_map, at.xz * 0.06).r * 0.4 + (grain - 0.5) * 0.03); // the grain hides steps in the smooth noise
	float px = length(fwidth(at.xz)) * 0.7;
	vec3 color;
	vec3 light = vec3(0.0);
	float rough = 0.42;
	float shade = 1.0;
	// Stones in the tar, or the pores of the paving: r and g = lean, b = roughness, a = light or dark
	vec4 grit = road ? texture(asphalt_map, at.xz / 1.9) : texture(concrete_map, at.xz / 1.3);
	vec2 lean = grit.rg * 2.0 - 1.0;
	if (road) {
		color = vec3(0.026, 0.028, 0.033) * (0.35 + 1.5 * grit.a) * (0.75 + 0.5 * wide);
		float paint = 0.0;
		float dash = 0.0;
		// How far along and across the road we are, and how far from the crossing
		float across = on_x ? d.x : d.y;
		float gap = on_x ? edge.y : edge.x;
		float wd = on_x ? w.x : w.y;
		float along = on_x ? at.z : at.x;
		if (!(on_x && on_z)) {
			float zebra = step(1.0, gap) * step(gap, 5.0) * step(0.5, fract(across / 1.1)) * step(abs(across), wd - 1.0);
			float stop = band(gap - 6.6, 0.22, px) * step(abs(across), wd - 0.6);
			float beyond = step(8.0, gap);
			dash = beyond * step(fract(along / 8.0), 0.5) * band(across, 0.09, px) * (wd > 8.0 ? 0.0 : 1.0);
			dash += beyond * step(fract(along / 8.0), 0.45) * band(abs(across) - 6.4, 0.08, px) * step(8.0, wd);
			dash += beyond * step(8.0, wd) * band(abs(across) - 0.22, 0.07, px);
			paint = max(max(zebra, stop), dash);
			// A thin light set into the road along both kerbs of the avenues
			float strip = band(abs(across) - wd + 0.55, 0.06, px) * step(8.0, wd) * beyond;
			// With bass, lights run along the kerbs, two stretches for every beat
			float run = pow(0.5 + 0.5 * cos((along / 24.0 - music_at.w * 0.5) * 6.28318), 3.0);
			light = mix(vec3(0.15, 0.9, 1.0), vec3(0.75, 0.35, 1.0), run * music.x * pulse.w) * strip * mix(2.6, 0.7 + music.x * (0.8 + 5.0 * run), pulse.w);
		} else if (w.x > 8.0 && w.y > 8.0) {
			// The scramble crossing: stripes on both diagonals
			for (float s = -1.0; s < 2.0; s += 2.0) {
				vec2 q = vec2(d.x + s * d.y, d.x - s * d.y) * 0.7071;
				paint = max(paint, step(abs(q.x), 2.6) * step(0.5, fract(q.y / 1.1)) * step(abs(q.y), 16.0));
			}
		}
		color = mix(color, vec3(0.42, 0.45, 0.47) * (0.45 + 0.8 * fine), paint * smoothstep(0.25, 0.5, grain + 0.18));
		float cover = 1.0 - smoothstep(0.42, 0.45, length(fract(at.xz / vec2(17.0, 23.0)) * vec2(17.0, 23.0) - vec2(4.0, 6.0)));
		color = mix(color, vec3(0.05, 0.052, 0.055), cover);
	} else {
		lean *= 0.55;
		vec2 tile = abs(fract(at.xz / 0.6) - 0.5);
		float groove = smoothstep(0.5 - 0.02 - px, 0.5, max(tile.x, tile.y)) * clamp(1.0 - px * 2.0, 0.0, 1.0);
		vec2 slab_id = floor(at.xz / 0.6);
		float vary = fract(sin(dot(slab_id, vec2(12.9, 78.2))) * 43758.5);
		color = vec3(0.075, 0.078, 0.085) * (0.6 + 0.35 * vary * clamp(1.0 - px * 2.0, 0.0, 1.0) + 0.5 * fine) * (1.0 - 0.75 * groove) * (0.35 + 1.0 * grit.a);
		float kerb = min(max(edge.x, 0.0) + (edge.x < 0.0 ? 99.0 : 0.0), max(edge.y, 0.0) + (edge.y < 0.0 ? 99.0 : 0.0));
		color = mix(color, vec3(0.13, 0.135, 0.14), step(kerb, 0.22));
		// The yellow guide strip for people who cannot see
		color = mix(color, vec3(0.30, 0.22, 0.03) * (0.6 + 0.6 * fine), step(1.35, kerb) * step(kerb, 1.68));
		puddle *= 0.65;
		rough = 0.5;
		// Less light reaches the foot of the walls and the gaps between them
		shade = kerb < 3.4 ? mix(0.30, 1.0, smoothstep(0.0, 2.2, 3.4 - kerb)) : 0.6;
		shade = mix(1.0, shade, built);
	}
	lean *= mix(1.0, 0.10, puddle);
	color *= mix(1.0, 0.42, puddle);
	float wet = mix(0.45, 1.0, puddle);
	// Small ripples: rain rings and rough asphalt bend the mirror picture
	vec2 cell = floor(at.xz * 1.6);
	float seed = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
	vec2 to = fract(at.xz * 1.6) - 0.5;
	float ring_time = fract(TIME * 0.9 + seed);
	float ring = sin((length(to) - ring_time * 0.5) * 60.0) * exp(-abs(length(to) - ring_time * 0.5) * 26.0) * (1.0 - ring_time) * step(0.45, seed) * smoothstep(0.03, 0.0, px * 0.3);
	vec2 bend = (vec2(texture(noise_map, at.xz * 5.3).r, texture(noise_map, at.zx * 5.3 + 0.5).r) - 0.5) * mix(0.016, 0.004, puddle) + normalize(to + 0.001) * ring * (0.012 + 0.030 * music.x * pulse.w) * puddle + lean * 0.020;
	float eye_far = length(VERTEX);
	bend /= 1.0 + eye_far * 0.04;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	vec3 up = normalize(facing + vec3(bend.x, 0.0, bend.y) * 2.0 + vec3(lean.x, 0.0, lean.y) * 0.55 * step(0.5, facing.y));
	float fresnel = 0.05 + 0.95 * pow(1.0 - clamp(dot(up, to_eye), 0.0, 1.0), 4.0);
	vec3 seen = vec3(0.0);
	if (mirror > 0.5 && facing.y > 0.5) {
		// Rough wet ground smears every light into a long vertical streak
		float smear = mix(0.12, 0.022, puddle);
		for (int i = 0; i < 9; i++) {
			float s = (float(i) - 3.0 + grain) / 6.0;
			seen += texture(reflection_texture, clamp(SCREEN_UV + bend + vec2(bend.x * 0.6, s * smear), vec2(0.002), vec2(0.998))).rgb * (1.0 - abs(s) * 0.5);
		}
		seen = min(seen / 6.5, vec3(2.0));
		// Lights stand out in wet ground, the dull haze between them hardly shows
		seen *= smoothstep(0.0, 0.42, max(seen.r, max(seen.g, seen.b))) * 0.85 + 0.15;
	}
	light += drop_wave(at) * vec3(0.05, 0.42, 0.55) * (road ? 0.30 + 0.5 * puddle : 0.2);
	ALBEDO = color;
	ROUGHNESS = mix(rough * (0.6 + 0.6 * grit.b), 0.06, puddle);
	SPECULAR = 0.5;
	AO = shade;
	AO_LIGHT_AFFECT = 0.6;
	NORMAL = normalize(mat3(VIEW_MATRIX) * up);
	EMISSION = light + (color * city_glow(at, facing) * 0.5 + neon_light(at, up, to_eye, color, wet * 0.8)) * shade + seen * (fresnel * 1.25 + 0.36 * wet) * wet * mix(0.45, 1.0, shade) * mix(0.55 + 0.75 * grit.a, 1.0, puddle);
}
