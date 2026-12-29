shader_type spatial;
uniform vec3 tint : source_color;
uniform float boost = 1.0;
varying vec3 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = vec2((w.x + w.z) * 3.2, w.y * 2.6);
	vec2 f = fract(g);
	float on = step(0.35, h(vec2(floor(g.y), floor(g.x / 14.0))));
	float lit = step(0.55, h(floor(g))) * on * step(0.15, f.x) * step(f.x, 0.85) * step(0.35, f.y) * step(f.y, 0.65);
	float far = clamp(fwidth(g.y) - 0.3, 0.0, 1.0);
	float ledge = step(0.94, fract(w.y * 0.22));
	vec3 col = mix(vec3(1.0, 0.72, 0.45), tint, step(0.5, h(floor(g / vec2(14.0, 6.0)) + 7.0)));
	ALBEDO = vec3(0.03, 0.045, 0.09);
	METALLIC = 0.5;
	ROUGHNESS = 0.3;
	EMISSION = (col * mix(lit, 0.08, far) * 0.9 + tint * ledge * 0.15) * boost;
}
