shader_type spatial;
// Building walls with lit windows. INSTANCE_CUSTOM: random, tint, brightness, unused
uniform float boost = 1.0;
varying vec3 p;
varying vec3 n;
varying flat vec4 id;
float h(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	p = (VERTEX + 0.5) * size;
	n = NORMAL;
	id = INSTANCE_CUSTOM;
}
void fragment() {
	float wall = step(abs(n.y), 0.5);
	float side = step(0.5, abs(n.x));
	vec2 g = vec2(mix(p.x, p.z, side) / 0.85, p.y / 2.3);
	vec2 cell = floor(g) + side * 57.0 + id.x * 991.0;
	vec2 f = fract(g);
	vec2 w = fwidth(g);
	float far = clamp(max(w.x, w.y) * 1.4 - 0.5, 0.0, 1.0);
	// Lights come in clusters, and a few whole floors stay on
	float block = h(floor(cell / vec2(11.0, 6.0)));
	float floor_on = step(0.93, h(vec2(floor(g.y), id.x * 31.0)));
	float chance = id.z * (0.03 + 0.55 * block * block * block + 0.6 * floor_on);
	float lit = step(1.0 - chance, h(cell));
	vec2 frame = smoothstep(vec2(0.2, 0.36) - w, vec2(0.2, 0.36) + w, f) * (1.0 - smoothstep(vec2(0.8, 0.7) - w, vec2(0.8, 0.7) + w, f));
	float shape = frame.x * frame.y;
	float light = mix(lit * shape, chance * 0.2, far);
	vec3 warm = vec3(1.0, 0.7, 0.42);
	vec3 cold = mix(vec3(0.4, 0.8, 1.0), vec3(0.3, 0.4, 1.0), step(0.75, id.y));
	vec3 col = mix(warm, cold, step(0.3 + 0.5 * id.y, h(floor(cell / vec2(3.0, 1.0)) + 3.7)));
	float strip = step(0.985, h(vec2(floor(g.y), id.x * 77.0))) * step(0.42, f.y) * step(f.y, 0.62) * step(0.35, h(vec2(floor(g.x / 14.0), floor(g.y))));
	// Panel joints and ledges keep big walls from looking flat
	float joint = max(step(0.94, fract(p.y / 13.8)), step(0.965, fract(mix(p.x, p.z, side) / 6.8)));
	ALBEDO = mix(vec3(0.045, 0.06, 0.085), vec3(0.015, 0.02, 0.03), max(shape * wall, joint * 0.8)) * (0.6 + 0.6 * id.x);
	METALLIC = 0.2;
	ROUGHNESS = mix(0.6, 0.2, shape * wall);
	EMISSION = wall * boost * (col * light * (0.35 + 1.5 * h(cell + 9.1)) + cold * strip * 0.8);
}
