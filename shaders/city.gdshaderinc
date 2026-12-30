// Shared by every building surface.
uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float boost = 1.0;
uniform float wash = 1.0; // how much of the city's glow climbs the walls

// The city below is one huge soft light. This tints walls teal, blue or magenta by district,
// stronger towards the street, the way real neon light bounces around.
vec3 city_glow(vec3 at, vec3 normal) {
	float district = texture(noise_map, at.xz * 0.0011 + at.y * 0.0004).r;
	float second = texture(noise_map, at.zx * 0.0017 + 0.37).r;
	vec3 tint = mix(vec3(0.05, 0.30, 0.42), vec3(0.42, 0.07, 0.30), smoothstep(0.52, 0.66, district));
	tint = mix(tint, vec3(0.06, 0.16, 0.42), smoothstep(0.55, 0.70, second));
	float depth = exp(-max(at.y - 25.0, 0.0) / 62.0);
	return tint * (0.24 + wash * depth) * (0.75 - 0.35 * normal.y);
}

// The neon lamps, added up by city/light_map.gd
uniform sampler2D light_map : filter_linear, repeat_disable, hint_default_black;
uniform vec3 map_corner;
uniform vec3 map_size = vec3(1.0);

vec4 map_slice(vec2 inside, float slice, float half_side) {
	vec2 cell = vec2(mod(slice, 8.0), floor(slice / 8.0));
	vec2 uv = (cell + clamp(inside, vec2(0.02), vec2(0.98))) / vec2(8.0, 8.0);
	return textureLod(light_map, vec2((uv.x + half_side) * 0.5, uv.y), 0.0);
}

// surface = its color, shine = how wet or polished it is
vec3 neon_light(vec3 at, vec3 normal, vec3 to_eye, vec3 surface, float shine) {
	vec3 p = (at - map_corner) / map_size;
	if (any(lessThan(p, vec3(0.0))) || any(greaterThan(p, vec3(1.0)))) {
		return vec3(0.0);
	}
	float z = p.z * 63.0;
	float low = floor(z);
	float high = min(low + 1.0, 63.0);
	vec3 color = mix(map_slice(p.xy, low, 0.0).rgb, map_slice(p.xy, high, 0.0).rgb, z - low);
	color /= 1.0 + max(color.r, max(color.g, color.b)) * 0.35; // never burns out
	vec3 way = mix(map_slice(p.xy, low, 1.0).rgb, map_slice(p.xy, high, 1.0).rgb, z - low) * 2.0 - 1.0;
	float focus = clamp(length(way), 0.0, 1.0);
	way = normalize(way + vec3(0.0001));
	float facing_it = mix(0.45, max(dot(normal, way), 0.0), focus);
	// Smooth surfaces give a small bright glint, rough ones a wide soft one
	float sharp = exp2(1.0 + clamp(shine, 0.0, 1.0) * 6.0);
	float glint = pow(max(dot(reflect(-to_eye, normal), way), 0.0), sharp) * focus * shine * (sharp + 6.0) / 20.0;
	return color * (surface * facing_it + glint * 0.05);
}

// What a polished surface sees some metres away in this direction: the colors of the neon there
vec3 neon_mirror(vec3 at, vec3 way, float metres) {
	vec3 p = (at + way * metres - map_corner) / map_size;
	if (any(lessThan(p, vec3(0.0))) || any(greaterThan(p, vec3(1.0)))) {
		return vec3(0.0);
	}
	vec3 c = map_slice(p.xy, floor(p.z * 63.0 + 0.5), 0.0).rgb;
	return c / (1.0 + max(c.r, max(c.g, c.b)) * 0.35);
}

// Dirt that runs down the walls
float streaks(vec2 wall) {
	return texture(noise_map, wall * vec2(0.055, 0.0035)).r * 0.6 + texture(noise_map, wall * vec2(0.017, 0.011)).r * 0.4;
}
