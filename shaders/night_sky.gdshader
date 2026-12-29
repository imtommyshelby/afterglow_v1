shader_type sky;
// Never seen directly: it is what wet glass and metal reflect. Haze, with patches of neon near the skyline.
float h(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void sky() {
	float up = EYEDIR.y;
	float turn = atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5;
	vec3 c = mix(vec3(0.030, 0.085, 0.115), vec3(0.008, 0.018, 0.030), smoothstep(-0.1, 0.6, up));
	for (int i = 0; i < 12; i++) {
		float k = float(i);
		vec2 d = vec2(abs(fract(turn - h(k) + 0.5) - 0.5) * 6.0, up - 0.05 - 0.35 * h(k + 40.0));
		vec3 n = h(k + 9.0) < 0.45 ? vec3(0.1, 0.8, 1.0) : (h(k + 9.0) < 0.75 ? vec3(1.0, 0.15, 0.45) : vec3(1.0, 0.6, 0.25));
		c += n * exp(-dot(d, d) * (18.0 + 60.0 * h(k + 3.0))) * 0.5;
	}
	COLOR = c;
}
