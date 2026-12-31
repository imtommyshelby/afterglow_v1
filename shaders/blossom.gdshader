shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Cherry blossoms, five petals each. They open one after another while "bloom" rises.
uniform float bloom = 0.0;
varying float open;
varying float who;
void vertex() {
	who = INSTANCE_CUSTOM.y;
	open = smoothstep(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.x + 0.08, bloom * 1.08);
	VERTEX *= mix(0.16, 1.0, open);
	VERTEX.y += sin(TIME * 1.3 + who * 40.0) * 0.012;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x) + who * 6.0;
	float r = length(p);
	float k = abs(fract(a / 6.28319 * 5.0) - 0.5) * 2.0; // 0 between two petals, 1 in the middle of one
	float rim = 0.45 + 0.50 * sqrt(1.0 - k * 0.98) - 0.12 * smoothstep(0.12, 0.0, 1.0 - k);
	rim = mix(rim, 0.95 - 0.55 * k * k, 0.6);
	if (r > rim) {
		discard;
	}
	vec3 c = mix(vec3(0.95, 0.22, 0.45), vec3(1.0, 0.70, 0.82), smoothstep(0.05, 0.75, r));
	c = mix(vec3(1.0, 0.85, 0.35), c, smoothstep(0.10, 0.16, r));
	ALBEDO = mix(vec3(0.35, 0.05, 0.14), c * (0.62 + 0.25 * fract(who * 7.0)), open);
}
