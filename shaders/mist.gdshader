shader_type fog;
global uniform vec4 music;
global uniform vec4 pulse;
// Mist over the whole city, lit by the neon light map
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_black;
uniform vec3 map_corner;
uniform vec3 map_size = vec3(1.0);
uniform float strength = 0.36;
uniform vec3 haze = vec3(0.012, 0.047, 0.076); // the night air itself
vec3 slice(vec2 inside, float z) {
	vec2 cell = vec2(mod(z, 8.0), floor(z / 8.0));
	vec2 uv = (cell + clamp(inside, vec2(0.02), vec2(0.98))) / vec2(8.0, 8.0);
	return textureLod(light_map, vec2(uv.x * 0.5, uv.y), 0.0).rgb;
}
void fog() {
	vec3 p = clamp((WORLD_POSITION - map_corner) / map_size, vec3(0.0), vec3(1.0));
	float z = p.z * 63.0;
	float low = floor(z);
	vec3 c = mix(slice(p.xy, low), slice(p.xy, min(low + 1.0, 63.0)), z - low);
	c /= 1.0 + max(c.r, max(c.g, c.b)) * 0.5;
	// Rain haze washes every color a little towards teal
	c = mix(c, dot(c, vec3(0.35, 0.45, 0.2)) * vec3(0.45, 1.05, 1.3), 0.45);
	DENSITY = 0.0032;
	ALBEDO = vec3(0.6, 0.8, 0.9);
	// Godot rounds this glow down in coarse steps (blue the coarsest), which would turn dim mist green.
	// A little noise before the rounding averages out to the right color.
	vec3 grain = fract(sin(vec3(dot(WORLD_POSITION, vec3(12.99, 78.23, 37.72)), dot(WORLD_POSITION, vec3(39.35, 11.14, 83.16)), dot(WORLD_POSITION, vec3(73.16, 52.24, 9.15))) + TIME * 7.0) * 43758.55);
	// The mist glows with the energy of the song
	float big = mix(1.0, 0.45 + 0.95 * music.w, pulse.w);
	EMISSION = c * strength * big + haze * mix(1.0, big, 0.75) + grain * vec3(1.0 / 511.0, 1.0 / 511.0, 1.0 / 255.0) / DENSITY;
}
