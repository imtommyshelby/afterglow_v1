shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// A searchlight in the mist: bright in the middle, soft at the edges, fading with height
uniform float power = 0.0;
varying flat vec3 tint;
void vertex() {
	tint = COLOR.rgb;
}
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	ALBEDO = tint * edge * power * pow(UV.y * 2.0, 1.6) * smoothstep(0.0, 30.0, -VERTEX.z);
}
