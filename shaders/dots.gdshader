shader_type spatial;
// Small points of light running around a round tower
uniform vec3 color : source_color = vec3(0.75, 0.9, 1.0);
uniform float amount = 0.6;
float h(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453); }
varying float y;
void vertex() { y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec2 g = vec2(UV.x * 110.0, y * 1.6);
	float on = step(1.0 - amount, h(floor(g))) * step(0.25, fract(g.x)) * step(fract(g.x), 0.75) * step(0.3, fract(g.y)) * step(fract(g.y), 0.75);
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.4;
	EMISSION = color * on * (0.4 + h(floor(g) + 5.0));
}
