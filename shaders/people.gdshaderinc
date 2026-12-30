// How people move. Every person is one mesh; this bends legs, arms, hair and coat without a skeleton.
// UV2.x says which part a point belongs to: 0 body, 1 left leg, 2 right leg, 3 left arm, 4 right arm, 5 coat, 6 hair.
// INSTANCE_CUSTOM: x = step phase, y = walking speed 0 to 1, z = dancing 0 to 1, w = who (picks an idle pose)
uniform float beat = 0.0;
uniform float groove = 0.0; // seconds of music, runs with the song
vec3 bend(vec3 p, vec3 pivot, float a, float share) {
	float s = sin(a * share);
	float c = cos(a * share);
	p -= pivot;
	return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c) + pivot;
}
vec3 lean(vec3 p, vec3 pivot, float a, float share) {
	float s = sin(a * share);
	float c = cos(a * share);
	p -= pivot;
	return vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z) + pivot;
}
vec3 move(vec3 p, vec2 part, vec4 how, float time) {
	float code = floor(part.x + 0.5);
	float ph = how.x;
	float go = how.y;
	float dance = how.z * (1.0 - go);
	float run = smoothstep(0.55, 1.0, go);
	float who = how.w;
	float breathe = sin(time * 1.5 + who * 2.1);
	float swing = sin(groove * 6.2832 + who);
	float side = (code == 1.0 || code == 3.0) ? 1.0 : -1.0;
	float hip = sin(groove * 3.1416 + who) * dance;
	if (code == 1.0 || code == 2.0) {
		float step_ = sin(ph + (side > 0.0 ? 0.0 : 3.1416));
		float lift = max(0.0, cos(ph + (side > 0.0 ? 0.0 : 3.1416)));
		float knee = go * (0.35 + 0.55 * run + lift * (0.65 + 0.7 * run)) + dance * max(0.0, side * hip) * 0.55;
		p = bend(p, vec3(p.x, 0.50, 0.01), knee, 1.0 - smoothstep(0.44, 0.56, p.y));
		float thigh = -step_ * go * (0.42 + 0.30 * run) - go * 0.12 - dance * max(0.0, side * hip) * 0.30;
		p = bend(p, vec3(0.0, 0.94, 0.0), thigh, 1.0 - smoothstep(0.80, 0.97, p.y));
	} else if (code == 3.0 || code == 4.0) {
		float step_ = sin(ph + (side > 0.0 ? 3.1416 : 0.0));
		float elbow = -(0.10 + go * (0.25 + 1.1 * run) + dance * (1.25 + 0.35 * swing * side) + (mod(who, 3.0) < 1.0 && side > 0.0 ? 0.45 * (1.0 - go) : 0.0));
		p = bend(p, vec3(p.x, 1.115, 0.0), elbow, 1.0 - smoothstep(1.05, 1.18, p.y));
		float shoulder = -step_ * go * (0.40 + 0.35 * run) - dance * (0.45 + 0.35 * swing * side) + breathe * 0.012;
		float top = 1.0 - smoothstep(1.32, 1.42, p.y) * 0.5;
		p = bend(p, vec3(p.x, 1.37, 0.0), shoulder, top);
		p = lean(p, vec3(side * 0.17, 1.38, 0.0), side * (0.03 + dance * 0.22), top);
	} else if (code == 5.0) {
		float w = part.y;
		p.z += w * (-0.16 * go - 0.10 * run + 0.018 * sin(time * 1.3 + p.x * 6.0)) + w * sin(ph * 2.0 + p.x * 9.0) * 0.035 * go;
		p.x += w * 0.014 * sin(time * 1.1 + p.z * 5.0 + who);
	} else if (code == 6.0) {
		float w = part.y;
		p.z += w * (-0.11 * go - 0.12 * run + 0.020 * sin(time * 1.2 + p.x * 9.0 + who));
		p.x += w * (0.026 * sin(time * 0.9 + p.y * 5.0 + who) - hip * 0.05);
	}
	float upper = smoothstep(0.85, 1.15, p.y);
	p.y += breathe * 0.004 * upper;
	// The body rises and sinks with each step, leans into a run, and sways while dancing
	p = bend(p, vec3(0.0, 0.95, 0.0), 0.05 * go + 0.16 * run, upper);
	p.y += -abs(sin(ph)) * 0.030 * go + 0.015 * go - dance * (0.035 + 0.030 * swing);
	p.x += dance * hip * 0.055 * smoothstep(0.1, 0.95, p.y);
	p = lean(p, vec3(0.0, 0.95, 0.0), hip * 0.10 + (1.0 - go) * 0.012 * sin(time * 0.5 + who), upper);
	return p;
}
