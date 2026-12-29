shader_type canvas_item;
uniform float bass;

void fragment() {
	float line = step(0.5, fract(UV.y * 240.0));
	float edge = smoothstep(0.35, 0.8, distance(UV, vec2(0.5)));
	COLOR = vec4(0.1, 0.0, 0.2, line * 0.07 + edge * (0.5 + bass * 0.2));
}
