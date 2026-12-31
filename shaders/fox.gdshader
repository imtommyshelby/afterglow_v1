shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// A spirit made of light. It leaps through the air, its tails flow behind it.
uniform float run = 0.0;    // the leap, runs with time
uniform float glow = 1.0;   // 0.3 = resting, 1 = singing
uniform float tilt = 0.0;   // climbing or diving
varying float tail;
varying vec3 at;
void vertex() {
	vec3 p = VERTEX; // nose towards +Z, up is Y
	float code = UV2.x;
	float t = UV2.y;
	float back = -p.z;
	float s = sin(run);
	if (code > 2.5) {
		float wave = run * 0.8 - t * 4.2 + (code - 3.0) * 1.7;
		p.y += (sin(wave) * 0.20 + sin(wave * 0.6 + 1.0) * 0.10) * t * t * 1.3 - tilt * t * t * 0.7;
		p.x += cos(wave * 0.8) * 0.13 * t;
	} else if (code > 0.5) {
		// Front legs reach out while the hind legs push, then they gather below the body
		float a = (code < 1.5 ? 0.42 * s - 0.12 : -0.45 * s + 0.10);
		vec3 hip = code < 1.5 ? vec3(p.x, 0.0, 0.30) : vec3(p.x, 0.03, -0.34);
		vec3 q = p - hip;
		float c = cos(a * smoothstep(0.0, 0.35, t));
		float d = sin(a * smoothstep(0.0, 0.35, t));
		p = hip + vec3(q.x, q.y * c + q.z * d, q.z * c - q.y * d);
	}
	// The back arches and stretches
	p.y += (cos(clamp(back, -0.9, 0.6) * 2.6) - 0.6) * 0.055 * s;
	p.y += tilt * -back * 0.16;
	tail = max(0.0, code - 2.0) > 0.0 ? t : 0.0;
	VERTEX = p;
	at = p;
}
void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c = COLOR.rgb;
	bool mark = COLOR.a < 0.5;
	bool dark = dot(c, vec3(1.0)) < 0.2;
	vec3 light = c * (0.34 + 0.20 * NORMAL.y) + vec3(0.25, 0.75, 1.0) * pow(edge, 2.2) * 1.5;
	if (mark) {
		light = c * 1.5;
	}
	if (dark) {
		light = c * 0.5;
	}
	// Light runs slowly from the chest to the tips of the tails
	light += vec3(0.35, 0.65, 1.0) * 0.18 * (0.5 + 0.5 * sin(at.z * 7.0 + run * 0.9));
	ALBEDO = light * mix(0.55, 1.45, glow);
	ALPHA = clamp(mix(0.80, 1.0, edge) * (1.0 - 0.55 * smoothstep(0.55, 1.0, tail)), 0.0, 1.0) * mix(0.75, 1.0, glow);
	if (mark || dark) {
		ALPHA = 1.0;
	}
}
