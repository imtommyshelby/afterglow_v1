shader_type canvas_item;
// Dark lines between the little lamps of a station display.
void fragment() {
	vec2 p = fract(FRAGCOORD.xy / 3.0);
	float gap = max(step(0.67, p.x), step(0.67, p.y));
	COLOR = vec4(0.0, 0.0, 0.0, gap * 0.30);
}
