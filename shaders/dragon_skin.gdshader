shader_type spatial;
uniform float glow = 1.0;
void fragment() {
	vec2 uv = UV * vec2(22.0, 12.0);
	uv.x += step(1.0, mod(uv.y, 2.0)) * 0.5;
	float edge = smoothstep(0.35, 0.55, length(fract(uv) - vec2(0.5, 0.25)));
	float line = step(0.93, fract(UV.x * 6.0 + 0.15 * step(0.5, fract(UV.y * 7.0))));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.12, 0.2, 0.6), vec3(0.02, 0.02, 0.14), edge);
	METALLIC = 0.35;
	ROUGHNESS = 0.3;
	EMISSION = mix(vec3(0.0, 0.7, 1.0), vec3(1.0, 0.08, 0.6), step(0.5, fract(UV.x * 3.0))) * line * glow * 1.4 + vec3(0.15, 0.2, 0.9) * rim * 0.8 + ALBEDO * 0.25;
}
