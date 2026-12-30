// How people move. Every person is one mesh; this bends legs, feet, arms, hair and coat without a skeleton.
// UV2.x says which part a point belongs to: 0 body, 1 left leg, 2 right leg, 3 left arm, 4 right arm, 5 coat, 6 hair.
// INSTANCE_CUSTOM: x = step phase, y = speed 0 to 1 (0.3 = walking, 0.5 = jogging, 1 = 7 metres a second), z = dancing 0 to 1, or minus
// how much they are in the air, w = who (picks an idle pose). Needs wardrobe.gdshaderinc first: columns 8 and 9 hold how
// far this person's hair and coat swing right now, worked out in city/people.gd.
uniform float beat = 0.0;
uniform float groove = 0.0; // seconds of music, runs with the song
uniform float size = 1.0;   // height of this character compared with the clay model
const float KNEE = 0.521;
const float HIP = 1.005;
const float ANKLE = 0.105;
const float ELBOW = 1.178;
const float SHOULDER = 1.420;
vec3 bend(vec3 p, vec3 pivot, float a) { // around the left-right line: plus = the part below swings back
	float s = sin(a);
	float c = cos(a);
	p -= pivot;
	return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c) + pivot;
}
vec3 lean(vec3 p, vec3 pivot, float a) { // sideways
	float s = sin(a);
	float c = cos(a);
	p -= pivot;
	return vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z) + pivot;
}
vec3 twist(vec3 p, float a) { // around the spine
	float s = sin(a);
	float c = cos(a);
	return vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s);
}
// How far forward a limb is through a step, from -1 to 1
float gait(float ph) {
	return asin(0.95 * sin(ph)) / 1.2532;
}
// How long one step is, in metres. stride() in city/people.gd uses the same numbers, so that feet never slide
float step_length(float go) {
	return 0.42 + 1.55 * go;
}
// How far the hips are above or below their resting height. Walking: lowest with both feet on the ground.
// Running: lowest on one leg, highest in flight
float hip_height(float ph, float far, float run) {
	return mix(-0.012 - 0.125 * far * far * mix(0.18, 1.0, 0.5 - 0.5 * cos(2.0 * ph)), -0.085 + 0.036 * cos(2.0 * (ph - 0.848)), run);
}
// Puts the foot where it belongs, then works out how the leg must bend to reach it.
// Returns: thigh forward, knee, ankle
vec3 leg_angles(float f, float ph, float far, float run) {
	const float UPPER = 0.4843;
	const float LOWER = 0.4172;
	float ground = mix(0.57, 0.26, run); // the part of the time that this foot is on the ground
	float u = fract(f / 6.28319 - 0.25);
	float a = ground * far;
	float middle = mix(-0.015, -0.12, run);
	float toes_up = mix(0.30, 0.05, run);
	float heel_up = mix(0.90, 1.0, run);
	float z;
	float pitch;
	float lift = 0.0;
	if (u < ground) { // standing: moves back exactly as fast as you go forward
		float t = u / ground;
		z = middle + a * (1.0 - 2.0 * t);
		pitch = heel_up * pow(smoothstep(0.42, 1.0, t), 1.2) - toes_up * (1.0 - smoothstep(0.0, 0.22, t));
	} else { // swinging forward again
		float w = (u - ground) / (1.0 - ground);
		float w2 = w * w;
		float w3 = w2 * w;
		float speed = -2.0 * a / ground * (1.0 - ground);
		z = (2.0 * w3 - 3.0 * w2 + 1.0) * (middle - a) + (2.0 * w3 - 3.0 * w2 + w) * speed + (3.0 * w2 - 2.0 * w3) * (middle + a);
		pitch = mix(heel_up, -toes_up, smoothstep(0.0, 0.85, w));
		lift = mix(0.035, 0.30, run) * pow(max(sin(3.14159 * pow(w, 0.8)), 0.0), 1.3);
	}
	// The foot rolls over its heel when it lands and over its toes when it leaves
	vec2 ankle = pitch > 0.0 ? vec2(0.11 - 0.11 * cos(pitch) + 0.105 * sin(pitch), 0.11 * sin(pitch) + 0.105 * cos(pitch))
		: vec2(-0.07 + 0.07 * cos(pitch) + 0.105 * sin(pitch), -0.07 * sin(pitch) + 0.105 * cos(pitch));
	vec2 to = vec2(z + ankle.x + 0.005, HIP + hip_height(ph, far, run) - ankle.y - lift);
	float d = min(length(to), (UPPER + LOWER) * 0.9985);
	float knee = 3.14159 - acos(clamp((UPPER * UPPER + LOWER * LOWER - d * d) / (2.0 * UPPER * LOWER), -1.0, 1.0)) - 0.112;
	float forward = atan(to.x, to.y) + acos(clamp((UPPER * UPPER + d * d - LOWER * LOWER) / (2.0 * UPPER * d), -1.0, 1.0)) - 0.035;
	return vec3(forward, knee, pitch + forward - knee);
}
vec3 move(vec3 p, vec2 part, vec4 how, float time) {
	p /= size;
	float code = floor(part.x + 0.5);
	float ph = how.x;
	float go = how.y;
	float on = smoothstep(0.0, 0.10, go);
	float run = smoothstep(0.33, 0.50, go);
	float air = clamp(-how.z, 0.0, 1.0);
	float dance = max(how.z, 0.0) * (1.0 - on);
	float who = how.w;
	float still = (1.0 - on) * (1.0 - dance) * (1.0 - air);
	on *= 1.0 - air;
	float far = step_length(go);
	float reach = min(0.52 * far, 0.80) * on; // how wide the arms and the coat swing
	float breathe = sin(time * 1.5 + who * 2.1);
	float swing = sin(groove * 6.2832 + who);
	float side = (code == 1.0 || code == 3.0) ? 1.0 : -1.0;
	float hip = sin(groove * 3.1416 + who) * dance;
	bool leg = code == 1.0 || code == 2.0;
	bool arm = code == 3.0 || code == 4.0;
	// Standing: the weight rests on one leg, and slowly changes over
	float rest = (mod(floor(who), 2.0) < 0.5 ? 1.0 : -1.0) * (0.75 + 0.25 * sin(time * 0.23 + who)) * still;
	if (leg) {
		float f = ph + (side > 0.0 ? 0.0 : 3.1416);
		float free = max(0.0, -side * rest);
		float beat_leg = dance * max(0.0, side * hip);
		// Standing, dancing and jumping: thigh, knee, ankle
		vec3 a = vec3(beat_leg * 0.34 + free * 0.24 + air * (side > 0.0 ? 0.85 : 0.10), beat_leg * 0.60 + free * 0.34 + air * (side > 0.0 ? 1.25 : 0.70), 0.0);
		a.z = (a.x - a.y) * (1.0 - air) + air * 0.55;
		if (on > 0.0) {
			a = mix(a, leg_angles(f, ph, far, run), on);
		}
		float forward = a.x;
		float knee = a.y;
		float foot = a.z;
		vec3 ankle = vec3(p.x, ANKLE, -0.02);
		p = mix(p, bend(p, ankle, foot), 1.0 - smoothstep(0.075, 0.165, p.y));
		p = bend(p, vec3(p.x, KNEE, 0.012), knee * (1.0 - smoothstep(KNEE - 0.075, KNEE + 0.075, p.y)));
		float top = 1.0 - smoothstep(HIP - 0.17, HIP + 0.02, p.y);
		p = bend(p, vec3(0.0, HIP, -0.005), -forward * top);
		// Feet land closer to the middle line than the hips are
		p = lean(p, vec3(side * 0.08, HIP, 0.0), (-side * 0.050 * on - side * free * -0.10) * top);
	} else if (arm) {
		float f = ph + (side > 0.0 ? 3.1416 : 0.0) - 0.22;
		float forward = gait(f) * reach * 0.85;
		float low = 1.0 - smoothstep(ELBOW - 0.065, ELBOW + 0.065, p.y);
		float pick = mod(floor(who), 4.0);
		float on_hip = (pick < 0.5 && side > 0.0) || (pick > 1.5 && pick < 2.5 && side < 0.0) ? still : 0.0; // one hand on the hip
		float elbow = 0.16 + on * (0.12 + 1.35 * run + (0.22 + 0.30 * run) * max(gait(f), 0.0)) + dance * (1.25 + 0.35 * swing * side) + air * 0.75;
		p = bend(p, vec3(p.x, ELBOW, 0.0), -elbow * low * (1.0 - on_hip));
		p = lean(p, vec3(side * 0.20, ELBOW, 0.0), -side * 1.62 * on_hip * low);
		float high = 1.0 - smoothstep(SHOULDER - 0.03, SHOULDER + 0.07, p.y) * 0.65;
		p = bend(p, vec3(p.x, SHOULDER, 0.0), (-forward + run * 0.12 - dance * (0.45 + 0.35 * swing * side) + breathe * 0.012 - air * 0.30 + on_hip * 0.30) * high);
		p = lean(p, vec3(side * 0.15, SHOULDER, 0.0), side * (0.04 + 0.05 * run + dance * 0.22 + air * 0.62 + on_hip * 0.66) * high);
	} else if (code == 5.0) {
		float w = part.y;
		// The front and back of a long coat are pushed by the leg on that side
		float f = ph + (p.x > 0.0 ? 0.0 : 3.1416);
		float push = gait(f) * reach * 0.55 * smoothstep(0.0, 0.05, abs(p.x));
		p.z += w * (p.z > 0.0 ? max(push, -0.05) : min(push, 0.05));
		vec3 s = wears(who, 9).xyz;
		p += s * w * w * vec3(1.0, 1.0, 1.0);
		p.x += w * 0.012 * sin(time * 1.1 + p.z * 5.0 + who) + w * sin(ph * 2.0 + p.z * 11.0) * 0.012 * on;
		p.z += w * 0.012 * sin(time * 1.4 + p.x * 7.0 + who);
	} else if (code == 6.0) {
		float w = part.y;
		vec3 s = wears(who, 8).xyz;
		// The tips follow later than the roots, and every strand a little differently
		p += s * w * (0.85 + 0.30 * sin(p.x * 60.0 + p.y * 9.0));
		p.z += w * 0.016 * sin(time * 1.2 + p.x * 9.0 + who);
		p.x += w * (0.020 * sin(time * 0.9 + p.y * 5.0 + who) - hip * 0.05);
	}
	float upper = (arm || code == 6.0) ? 1.0 : (leg ? 0.0 : smoothstep(0.98, 1.24, p.y));
	p.y += breathe * 0.004 * upper;
	// Hips and shoulders turn against each other with every step. The head keeps looking ahead
	float turn = gait(ph) * on;
	float hips = -turn * (0.13 + 0.06 * run) * (leg ? smoothstep(0.30, HIP, p.y) : 1.0);
	float chest = turn * (0.11 + 0.10 * run);
	p = twist(p, mix(hips, chest, upper) * ((code == 6.0 || p.y > 1.52) ? 0.0 : 1.0));
	// Leaning into a run
	p = bend(p, vec3(0.0, HIP, 0.0), -(0.035 * on + 0.17 * run + air * 0.10) * -upper);
	// Weight moves over the standing foot, and that hip rises
	float over = -cos(ph) * on;
	float sway = over * 0.020 * (1.0 - 0.5 * run) + rest * 0.034 + dance * hip * 0.055;
	p.x += sway * smoothstep(0.05, HIP, p.y);
	p = lean(p, vec3(0.0, HIP, 0.0), (rest * 0.075 - over * 0.022 + hip * 0.10) * (leg ? 0.0 : mix(-0.6, 1.0, upper)));
	p.y += hip_height(ph, far, run) * on - dance * (0.035 + 0.030 * swing) - abs(rest) * 0.004;
	return p * size;
}
