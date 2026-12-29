shader_type spatial;
render_mode unshaded;
varying vec4 tint;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { tint = COLOR; }
void fragment() {
	float aspect = fwidth(UV.y) / max(fwidth(UV.x), 0.00001);
	vec2 cell = UV * floor(vec2(clamp(aspect * 2.0, 1.0, 8.0), clamp(2.0 / aspect, 1.0, 12.0)));
	vec2 f = fract(cell);
	float glyph = step(0.45, h(floor(cell * 5.0) + tint.rg * 31.0)) * step(0.18, f.x) * step(f.x, 0.82) * step(0.15, f.y) * step(f.y, 0.85);
	float border = step(min(min(UV.x, 1.0 - UV.x) / fwidth(UV.x), min(UV.y, 1.0 - UV.y) / fwidth(UV.y)), 1.5);
	ALBEDO = tint.rgb * (0.12 + glyph * tint.a * 1.3 + border * 1.8);
}
