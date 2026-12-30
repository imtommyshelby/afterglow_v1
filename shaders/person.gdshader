shader_type spatial;
render_mode unshaded;
// Anime shading: flat color, one hard shadow, colored light on both edges
#include "res://shaders/city.gdshaderinc"
#include "res://shaders/people.gdshaderinc"
uniform sampler2D faces : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 left_light : source_color = vec3(1.0, 0.25, 0.62);
uniform vec3 right_light : source_color = vec3(0.20, 0.85, 1.0);
uniform float seen = 1.0;   // 0 to 1: arriving residents are drawn in from the feet up
varying vec3 at;
varying vec3 facing;
varying vec3 local;
varying flat vec4 id;
void vertex() {
	id = INSTANCE_CUSTOM;
	local = NORMAL;
	VERTEX = move(VERTEX, UV2, INSTANCE_CUSTOM, TIME);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 base = COLOR.rgb;
	bool hair = UV.x > 1.5;
	if (UV.x >= 0.0 && UV.x <= 1.0 && local.z > 0.05) {
		vec4 paint = texture(faces, UV);
		base = mix(base, paint.rgb, paint.a);
	}
	vec3 n = normalize(facing);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	// Which way does most neon come from here, and what color is it?
	vec3 p = clamp((at - map_corner) / map_size, 0.0, 1.0);
	float z = floor(p.z * 63.0 + 0.5);
	vec3 near = map_slice(p.xy, z, 0.0).rgb;
	vec3 way = map_slice(p.xy, z, 1.0).rgb * 2.0 - 1.0;
	float power = dot(near, vec3(0.3, 0.5, 0.2));
	vec3 tint = near / max(max(near.r, max(near.g, near.b)), 0.05);
	vec3 key = normalize(way * 1.2 + vec3(0.25, 0.75, 0.15) + to_eye * 0.55);
	float lit = smoothstep(0.02, 0.10, dot(n, key) - (hair ? 0.12 : 0.16));
	vec3 shade = base * vec3(0.36, 0.34, 0.56);
	float bright = 0.42 + 0.50 * clamp(power * 0.9, 0.0, 1.0);
	vec3 color = mix(shade, base, lit) * bright * mix(vec3(1.0), tint * 1.25, 0.32);
	if (hair) {
		// The bright band around anime hair
		float ring = smoothstep(0.16, 0.20, UV.y + 0.03 * sin(UV.x * 40.0)) * smoothstep(0.31, 0.27, UV.y + 0.03 * sin(UV.x * 40.0));
		color += (base * 0.6 + 0.12) * ring * lit * bright;
	}
	vec3 v = normalize(NORMAL);
	float edge = 1.0 - clamp(dot(v, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.50, 0.60, edge) * smoothstep(-0.75, 0.1, v.y);
	vec3 rims = v.x < 0.0 ? left_light : right_light;
	color += rims * rim * (0.40 + base * 0.7) * (0.55 + 0.45 * beat);
	if (COLOR.a < 0.5) {
		color = COLOR.rgb * (1.9 + beat * 1.2);
	}
	// Arriving: a line of light climbs up the body
	float top = seen * 2.3;
	if (at.y - MODEL_MATRIX[3].y > top) {
		discard;
	}
	color += right_light * 3.0 * smoothstep(top - 0.10, top, at.y - MODEL_MATRIX[3].y) * step(seen, 0.99);
	ALBEDO = color;
}
