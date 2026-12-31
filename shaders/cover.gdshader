shader_type canvas_item;
// The album cover with round corners. Without a cover: a small neon record.
uniform bool empty = true;
void fragment() {
	vec2 q = abs(UV - 0.5) - 0.5 + 0.16;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.16;
	if (empty) {
		float r = length(UV - 0.5);
		float rings = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(r * 95.0)) * step(0.15, r) * step(r, 0.40);
		vec3 c = vec3(0.02, 0.03, 0.06) + vec3(0.08, 0.16, 0.24) * rings;
		c += vec3(1.0, 0.45, 0.68) * smoothstep(0.02, 0.0, abs(r - 0.42)) * 0.9 + vec3(0.4, 0.92, 1.0) * smoothstep(0.11, 0.09, r) * step(0.03, r) * 0.8;
		COLOR = vec4(c, 1.0);
	}
	COLOR.a *= 1.0 - smoothstep(-0.012, 0.004, d);
}
