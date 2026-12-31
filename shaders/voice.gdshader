shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The line of light behind the fox: it draws the melody you sang.
uniform vec4 path[64]; // place, and how bright: 0 = you were silent
varying float bright;
varying float along;
void vertex() {
	int i = int(UV.x * 63.0 + 0.5);
	vec3 a = path[max(i - 1, 0)].xyz;
	vec3 b = path[min(i + 1, 63)].xyz;
	vec3 way = normalize(b - a + vec3(0.0001, 0.0, 0.0));
	vec3 side = normalize(cross(way, CAMERA_POSITION_WORLD - path[i].xyz));
	along = UV.x;
	bright = path[i].w;
	VERTEX = path[i].xyz + side * (UV.y - 0.5) * 0.30 * (1.0 - along * 0.7);
}
void fragment() {
	float d = abs(UV.y - 0.5) * 2.0;
	float core = smoothstep(0.35, 0.0, d) + 0.35 * smoothstep(1.0, 0.0, d);
	vec3 c = mix(vec3(0.45, 0.95, 1.0), vec3(1.0, 0.35, 0.70), along);
	ALBEDO = c * core * bright * (1.0 - along) * 0.9;
}
