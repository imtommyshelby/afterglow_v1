shader_type spatial;
// Dark floor with puddles. The mirror picture comes from the Smart Planar Reflector plugin.
uniform sampler2D reflection_texture : source_color, filter_linear, repeat_disable;
uniform float mirror = 1.0;
varying vec3 w;
float h(vec2 q) { return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = smoothstep(0.0, 1.0, fract(q));
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float puddle = smoothstep(0.35, 0.7, noise(w.xz * 0.7) * 0.7 + noise(w.xz * 2.3) * 0.3);
	vec2 rough = (vec2(noise(w.xz * 7.0), noise(w.xz * 7.0 + 9.0)) - 0.5) * mix(0.005, 0.002, puddle);
	vec2 seam = abs(fract(w.xz / 1.6) - 0.5);
	float groove = step(0.494, max(seam.x, seam.y));
	float fresnel = mix(0.12, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5));
	ALBEDO = vec3(0.022, 0.026, 0.034) * mix(1.0, 0.45, puddle) * (1.0 - 0.6 * groove);
	ROUGHNESS = mix(0.6, 0.12, puddle);
	METALLIC = 0.0;
	// Wet ground smears lights downward, puddles stay sharper
	vec3 seen = vec3(0.0);
	float smear = mix(0.05, 0.008, puddle);
	for (int i = 0; i < 6; i++) {
		seen += texture(reflection_texture, SCREEN_UV + rough + vec2(0.0, (float(i) - 2.5) * smear * 0.4)).rgb;
	}
	EMISSION = min(seen / 6.0, vec3(0.8)) * fresnel * mix(0.16, 0.55, puddle) * mirror * (1.0 - 0.7 * groove);
}
