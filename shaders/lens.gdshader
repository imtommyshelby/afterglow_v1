shader_type canvas_item;
// The camera itself: darker corners and a little film grain
uniform float grain = 0.022;
uniform float corners = 0.42;
float dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	vec2 p = UV - 0.5;
	float dark = smoothstep(0.35, 0.85, length(p * vec2(1.15, 1.0))) * corners;
	float speck = dice(floor(FRAGCOORD.xy) + fract(TIME * 7.13) * 91.0) - 0.5;
	float film = abs(speck) * grain;
	float all = dark * 0.8 + film;
	// Only the grain may be light. The darker corners stay black
	COLOR = vec4(vec3(step(0.0, speck) * 0.5 * film / max(all, 0.0001)), all);
}
