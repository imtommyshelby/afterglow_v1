shader_type spatial;
// Shopfronts, rendered in Blender with their own lamps. INSTANCE_CUSTOM: which shop, brightness, random
#include "res://shaders/city.gdshaderinc"
uniform sampler2D shops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 id;
varying vec3 at;
varying vec3 facing;
void vertex() {
	id = INSTANCE_CUSTOM;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec2 cell = vec2(mod(id.x, 4.0), floor(id.x / 4.0));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	// The inside of the shop shifts a little as you walk past, as if it had depth
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), facing));
	float inside = smoothstep(0.02, 0.10, UV.x) * smoothstep(0.98, 0.90, UV.x) * smoothstep(0.21, 0.30, UV.y) * smoothstep(1.0, 0.9, UV.y);
	vec2 slide = vec2(dot(to_eye, t), -to_eye.y) / max(dot(to_eye, facing), 0.45) * 0.0 * inside;
	vec3 c = texture(shops, (cell + clamp(UV + slide, 0.004, 0.996)) / vec2(4.0, 3.0)).rgb;
	float dirt = 0.7 + 0.5 * streaks(vec2(at.x + at.z, at.y));
	ALBEDO = c * 0.25;
	ROUGHNESS = 0.25;
	EMISSION = pow(c, vec3(1.25)) * id.y * (id.x == 1.0 ? 0.85 : 1.7) * dirt + neon_light(at, facing, to_eye, c * 0.25, 0.7);
}
