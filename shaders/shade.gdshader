shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// A soft dark spot under people, cars and poles, so that they stand on the ground. INSTANCE_CUSTOM.x = how dark
varying flat float dark;
void vertex() {
	dark = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	ALBEDO = vec3(0.0);
	ALPHA = dark * pow(smoothstep(1.0, 0.0, r), 1.4);
}
