// Who wears what. Every person owns one row of a small picture made by city/people.gd:
// 0 hair, 1 hair tips, 2 coat, 3 lining, 4 trousers, 5 glowing lines, 6 skin, 7 = how far arrived, how faded,
// 8 = how far the hair swings, 9 = how far the coat swings
// The models keep the colors they were made with; "was_" says which color is which, so it can be swapped.
uniform sampler2D wardrobe : filter_nearest, repeat_disable, hint_default_transparent;
uniform vec3 was_hair = vec3(-1.0);
uniform vec3 was_coat = vec3(-1.0);
uniform vec3 was_coat2 = vec3(-1.0);
uniform vec3 was_dark = vec3(-1.0);
uniform vec3 was_trim = vec3(-1.0);
uniform vec3 was_skin = vec3(-1.0);
vec4 wears(float who, int what) {
	return texelFetch(wardrobe, ivec2(what, int(who)), 0);
}
float apart(vec3 a, vec3 b) {
	vec3 d = abs(a - b);
	return max(d.r, max(d.g, d.b));
}
vec4 dye(vec4 c, vec2 uv, float who) {
	if (wears(who, 6).a < 0.5) {
		return c; // keeps its own colors
	}
	if (uv.x > 1.5) {
		// Hair: keep the light and dark of each lock, change the color, and fade towards the tips
		float shade = dot(c.rgb, vec3(0.33)) / max(dot(was_hair, vec3(0.33)), 0.01);
		return vec4(mix(wears(who, 0).rgb, wears(who, 1).rgb, smoothstep(0.35, 1.0, uv.y)) * clamp(shade, 0.45, 1.2), c.a);
	}
	if (c.a < 0.5) {
		return vec4(wears(who, 5).rgb * clamp(dot(c.rgb, vec3(1.0)) / max(dot(was_trim, vec3(1.0)), 0.05), 0.0, 1.0), c.a);
	}
	// Which of the original colors is this one closest to? Black parts stay black
	float best = min(apart(c.rgb, vec3(0.0097, 0.0103, 0.0194)), 0.03);
	int pick = -1;
	vec3 was[4] = vec3[4](was_coat, was_coat2, was_dark, was_skin);
	int column[4] = int[4](2, 3, 4, 6);
	for (int i = 0; i < 4; i++) {
		float d = apart(c.rgb, was[i]);
		if (d < best) {
			best = d;
			pick = column[i];
		}
	}
	if (apart(c.rgb, was_trim * 0.8) < best) {
		return vec4(wears(who, 5).rgb * 0.8, c.a);
	}
	if (pick >= 0) {
		return vec4(wears(who, pick).rgb, c.a);
	}
	return c;
}
// Forgotten people grow thin: a fixed pattern of holes, so nothing flickers
bool worn_away(vec2 pixel, float fade) {
	vec2 p = floor(mod(pixel, 4.0));
	float order = mod(p.x * 5.0 + p.y * 7.0 + p.x * p.y * 2.0, 16.0) / 16.0;
	return order < fade * 0.5;
}
