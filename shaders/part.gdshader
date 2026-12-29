shader_type spatial;
// Machinery, pipes, bridges and cars modelled in Blender. Vertex color is the surface; alpha 0 means it glows.
#include "res://shaders/city.gdshaderinc"
uniform float glow = 5.0;
varying vec3 at;
varying vec3 facing;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float solid = step(0.5, COLOR.a);
	float dirt = streaks(vec2(at.x + at.z, at.y * 3.0));
	ALBEDO = COLOR.rgb * solid * (0.35 + dirt);
	ROUGHNESS = clamp(0.25 + 0.5 * dirt, 0.1, 1.0);
	METALLIC = 0.45 * solid;
	EMISSION = COLOR.rgb * (1.0 - solid) * glow + ALBEDO * city_glow(at, facing)
		+ neon_light(at, normalize(facing), normalize(CAMERA_POSITION_WORLD - at), ALBEDO, 1.0 - ROUGHNESS) * solid;
}
