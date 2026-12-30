shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The dark ink line around people: the same body, a little bigger, seen from inside
#include "res://shaders/people.gdshaderinc"
uniform float seen = 1.0;
varying float high;
void vertex() {
	VERTEX = move(VERTEX, UV2, INSTANCE_CUSTOM, TIME);
	float far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * clamp(far * 0.0009, 0.0011, 0.010) * (COLOR.a < 0.5 || (UV.x >= 0.0 && UV.x <= 1.0 && NORMAL.z > 0.45) ? 0.0 : 1.0);
	high = (mat3(MODEL_MATRIX) * VERTEX).y;
}
void fragment() {
	if (high > seen * 2.3) {
		discard;
	}
	ALBEDO = COLOR.rgb * vec3(0.07, 0.06, 0.10) + vec3(0.003, 0.003, 0.006);
}
