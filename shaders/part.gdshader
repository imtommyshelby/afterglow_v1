shader_type spatial;
// Machinery, pipes, bridges and cars modelled in Blender. Vertex color is the surface.
// Its alpha: 1 = plain, about 0.7 = polished paint or glass, 0 = glows.
#include "res://shaders/city.gdshaderinc"
uniform float glow = 5.0;
uniform sampler2D metal_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 own;
varying vec3 own_way;
varying vec3 at;
varying vec3 facing;
void vertex() {
	own = VERTEX;
	own_way = NORMAL;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	float solid = step(0.5, COLOR.a);
	float paint = solid * step(COLOR.a, 0.9);
	float dirt = streaks(vec2(at.x + at.z, at.y * 3.0));
	vec3 side = abs(own_way);
	vec2 uv = side.y > 0.7 ? own.xz : (side.x > side.z ? own.zy : own.xy);
	vec4 worn = texture(metal_map, uv / 1.7);
	vec2 lean = (worn.rg * 2.0 - 1.0) * (1.0 - paint * 0.93);
	vec3 n = normalize(facing);
	vec3 t = normalize(cross(n, abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 bumpy = normalize(n + (t * lean.x + cross(t, n) * lean.y) * 0.55 * solid);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	vec3 color = COLOR.rgb * solid * mix((0.25 + dirt) * (0.35 + 0.85 * worn.a), 1.0, paint);
	ALBEDO = color;
	NORMAL = normalize(mat3(VIEW_MATRIX) * bumpy);
	ROUGHNESS = mix(clamp((0.2 + 0.5 * dirt) * (0.5 + 1.1 * worn.b), 0.1, 1.0), 0.09, paint);
	METALLIC = mix(0.45, 0.15, paint) * solid;
	// Paint and wet metal show the neon around them
	float sheen = 0.06 + 0.94 * pow(1.0 - clamp(dot(bumpy, to_eye), 0.0, 1.0), 5.0);
	vec3 mirrored = neon_mirror(at, reflect(-to_eye, bumpy), 7.0) * sheen * solid * mix(0.25, 1.1, paint);
	EMISSION = COLOR.rgb * (1.0 - solid) * glow + color * city_glow(at, facing) + mirrored
		+ neon_light(at, bumpy, to_eye, color, 1.0 - ROUGHNESS) * solid;
}
