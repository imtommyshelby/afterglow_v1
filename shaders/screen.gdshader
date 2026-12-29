shader_type spatial;
render_mode unshaded;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform sampler2D art : source_color;
uniform float has_art = 0.0;
uniform float energy = 1.0;
void fragment() {
	float sun = step(length((UV - vec2(0.5, 0.42)) * vec2(1.0, 1.2)), 0.3);
	float bands = step(0.3, fract(UV.y * 11.0 - TIME * 0.15));
	vec3 c = mix(a, b, UV.y) * 0.4 + b * sun * (0.3 + 0.6 * bands);
	c += vec3(step(0.92, UV.y) * step(0.5, fract(UV.x * 9.0 - TIME * 0.4)));
	c = mix(c, texture(art, UV).rgb, has_art);
	ALBEDO = c * (0.85 + 0.15 * step(0.5, fract(UV.y * 90.0))) * energy * 1.4;
}
