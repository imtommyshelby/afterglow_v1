shader_type spatial;
// Indigo steel scales with circuits of light running through them. The long body is bent along the flight path here.
#include "res://shaders/city.gdshaderinc"
uniform sampler2D circuits : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool body = false;
uniform vec3 spine[64];
uniform float size = 5.5;
uniform float glow = 1.0;
uniform float heat = 0.0; // 0 to 1 while breathing fire: the throat and circuits heat up
varying vec3 at;
varying vec3 facing;
varying float along;
vec3 path(float u) {
	int i = clamp(int(u), 0, 62);
	vec3 a = spine[max(i - 1, 0)];
	vec3 b = spine[i];
	vec3 c = spine[i + 1];
	vec3 d = spine[min(i + 2, 63)];
	float t = clamp(u - float(i), 0.0, 1.0);
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
void vertex() {
	along = 0.0;
	if (body) {
		along = -VERTEX.z / 17.0;
		float u = along * 63.0;
		vec3 here = path(u);
		vec3 z = normalize(path(max(u - 0.4, 0.0)) - path(min(u + 0.4, 63.0)));
		vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
		vec3 y = cross(z, x);
		VERTEX = here + (x * VERTEX.x + y * VERTEX.y) * size;
		NORMAL = normalize(x * NORMAL.x + y * NORMAL.y + z * NORMAL.z);
	} else if (UV2.x > 1.5) {
		// Whiskers drift behind the head
		VERTEX += vec3(sin(TIME * 1.7 + VERTEX.x * 3.0), sin(TIME * 1.3 + 1.0), sin(TIME * 1.1)) * 0.07 * UV2.y;
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	if (COLOR.a < 0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = vec3(1.0, 0.06, 0.02) * (9.0 + 4.0 * glow);
	} else {
		vec3 lines = texture(circuits, UV).rgb;
		// A slow pulse runs from head to tail
		float pulse = 0.65 + 0.35 * sin(along * 40.0 - TIME * 2.2);
		float edge = pow(1.0 - clamp(dot(n, to_eye), 0.0, 1.0), 3.0);
		vec3 rim = mix(vec3(0.42, 0.08, 0.55), vec3(0.08, 0.34, 0.75), smoothstep(-0.3, 0.7, n.y));
		ALBEDO = COLOR.rgb;
		METALLIC = 0.75;
		ROUGHNESS = 0.32;
		// Its own soft moonlight from above keeps the scales readable against the night
		vec3 moon = COLOR.rgb * (vec3(0.55, 0.85, 1.3) * max(dot(n, normalize(vec3(0.3, 0.9, 0.35))), 0.0) * 0.62 + vec3(0.30, 0.20, 0.55) * 0.14);
		float shine = pow(max(dot(reflect(-to_eye, n), normalize(vec3(0.35, 0.8, 0.3))), 0.0), 22.0);
		EMISSION = moon + rim * edge * 0.42 + vec3(0.35, 0.6, 1.0) * shine * 0.26
			+ mix(lines, lines.brr * vec3(1.6, 0.6, 0.2) + lines, heat * 0.6) * (1.3 + glow * 1.7) * pulse
			+ neon_light(at, n, to_eye, COLOR.rgb * 1.6, 1.0);
	}
}
