shader_type spatial;
render_mode unshaded;
// Big LED screens. Dim, slow and out of focus until the signs step gives them real artwork.
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform sampler2D art : source_color;
uniform float has_art = 0.0;
uniform float energy = 1.0;
uniform vec2 metres = vec2(10.0);
float blob(vec2 p, vec2 c, float r) { return exp(-dot(p - c, p - c) / (r * r)); }
void fragment() {
	vec2 p = UV * metres / max(metres.x, metres.y);
	float t = TIME * 0.05;
	float shape = blob(p, vec2(0.25 + 0.1 * sin(t * 2.1), 0.3), 0.22) + 0.8 * blob(p, vec2(0.45, 0.65 + 0.1 * cos(t * 1.7)), 0.26);
	vec3 c = mix(a * 0.25, b, clamp(shape, 0.0, 1.0)) * (0.35 + 0.4 * shape);
	c = mix(c, texture(art, UV).rgb, has_art);
	vec2 led = UV * metres * 7.0;
	vec2 dots = smoothstep(0.5, 0.25, abs(fract(led) - 0.5));
	float far = clamp(max(fwidth(led.x), fwidth(led.y)) * 1.5, 0.0, 1.0);
	c *= mix(0.35 + 0.9 * dots.x * dots.y, 0.65, far);
	ALBEDO = c * energy * mix(2.3, 2.8, has_art);
}
