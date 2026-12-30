shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The dark ink line around people: the same body, a little bigger, seen from inside
#include "res://shaders/wardrobe.gdshaderinc"
#include "res://shaders/people.gdshaderinc"
varying flat vec4 state;
varying float high;
varying float hairy;
varying vec3 ink;
void vertex() {
	state = wears(INSTANCE_CUSTOM.w, 7);
	VERTEX = move(VERTEX, UV2, INSTANCE_CUSTOM, TIME);
	float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	hairy = UV.x > 1.5 ? 1.0 : 0.0;
	ink = dye(COLOR, UV, INSTANCE_CUSTOM.w).rgb;
	VERTEX += NORMAL * clamp(far * 0.0005, 0.0006, 0.006) * mix(1.0, 0.6, hairy) * (COLOR.a < 0.5 || (UV.x >= 0.0 && UV.x <= 1.0 && (NORMAL.z > 0.45 || VERTEX.z > 0.055 * size)) ? 0.0 : 1.0);
	high = (mat3(MODEL_MATRIX) * VERTEX).y;
}
void fragment() {
	if (state.a > 0.5 && (high > state.r * 2.3 || worn_away(FRAGCOORD.xy, state.g))) {
		discard;
	}
	ALBEDO = ink * mix(vec3(0.07, 0.06, 0.10), vec3(0.20, 0.16, 0.26), hairy) + vec3(0.003, 0.003, 0.006);
}
