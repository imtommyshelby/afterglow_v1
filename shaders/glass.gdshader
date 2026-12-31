shader_type canvas_item;
// Frosted glass: shows what is behind it, blurred, with a little of the album cover's color.
uniform sampler2D behind : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.10, 0.14, 0.24, 1.0);
uniform vec2 size = vec2(400.0, 100.0);
uniform float round = 22.0;
uniform float dark = 0.52;
float edge(vec2 p) { // distance to a rounded box, minus = inside
	vec2 d = abs(p - size * 0.5) - size * 0.5 + round;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - round;
}
void fragment() {
	vec2 p = UV * size;
	float d = edge(p);
	vec3 b = vec3(0.0);
	// Nine looks at a small copy of the picture make a wide, soft blur
	for (int i = 0; i < 9; i++) {
		vec2 o = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0);
		b += textureLod(behind, SCREEN_UV + o * SCREEN_PIXEL_SIZE * 11.0, 4.0).rgb;
	}
	b /= 9.0;
	vec3 c = mix(b, tint.rgb * (0.35 + 0.65 * dot(b, vec3(0.3, 0.6, 0.1))), 0.45);
	c = mix(c, tint.rgb * 0.16, dark);
	// Light catches the upper rim
	float rim = smoothstep(-1.8, -0.4, d);
	c += rim * mix(vec3(0.05), mix(tint.rgb, vec3(1.0), 0.45) * 0.42, 1.0 - UV.y);
	c += (1.0 - smoothstep(0.0, 26.0, p.y)) * 0.03;
	COLOR = vec4(c, (1.0 - smoothstep(-0.7, 0.7, d)) * COLOR.a);
}
