shader_type spatial;
render_mode skip_vertex_transform;
// Building walls. The surface comes from facades modelled in Blender, the lit rooms from a second picture.
// COLOR.r x 8 = style (office, homes, works, louvre)
// INSTANCE_CUSTOM: random, tint, window brightness, size of one window cell
#include "res://shaders/city.gdshaderinc"
uniform sampler2DArray color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray lights_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float curve = 0.0; // radius, for round walls
uniform vec4 solo = vec4(0.0);
varying vec3 local;
varying vec3 at;
varying vec3 facing;
varying vec3 along;
varying float across;
varying flat vec4 id;
varying flat float style;

void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	vec3 size = vec3(length(m[0]), length(m[1]), length(m[2]));
	mat3 turn = mat3(m[0] / size.x, m[1] / size.y, m[2] / size.z);
	vec3 n = normalize(NORMAL / size);
	vec3 t = abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	local = VERTEX * size;
	across = dot(local, t);
	id = solo.w > 0.0 ? solo : INSTANCE_CUSTOM;
	style = solo.w > 0.0 ? 3.0 : floor(COLOR.r * 8.0 + 0.5);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = turn * n;
	along = turn * t;
	mat3 view = mat3(VIEW_MATRIX);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = view * facing;
	TANGENT = view * (turn * t);
	BINORMAL = view * vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float wall = step(abs(facing.y), 0.7);
	float x = curve > 0.0 ? atan(local.x, local.z) * curve : across;
	vec2 cells = vec2(x / 1.3, at.y / 3.2) / id.w;
	vec2 uv = vec2(cells.x + floor(id.x * 16.0), -cells.y) / 16.0;
	vec2 rooms = vec2(cells.x + floor(id.x * 640.0), -cells.y + floor(id.y * 640.0)) / 64.0;
	vec3 orm = texture(orm_map, vec3(uv, style)).rgb;
	float glass = orm.r * wall;
	float dirt = streaks(vec2(x + id.x * 300.0, at.y));
	vec3 tone = mix(vec3(0.80, 0.90, 1.0), vec3(1.05, 0.93, 0.85), id.y) * (0.55 + 0.6 * fract(id.x * 7.3));
	vec3 color = texture(color_map, vec3(uv, style)).rgb * tone * mix(1.0, 0.25 + 1.1 * dirt, 1.0 - glass);
	color = mix(vec3(0.03), color, wall);
	ALBEDO = color;
	vec3 bump = mix(vec3(0.5, 0.5, 1.0), texture(normal_map, vec3(uv, style)).rgb, wall);
	NORMAL_MAP = bump;
	bump.xy = (bump.xy * 2.0 - 1.0) * 1.2;
	vec3 normal = normalize(along * bump.x + vec3(0.0, 1.0, 0.0) * bump.y + facing * sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.05)));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	NORMAL_MAP_DEPTH = 1.2;
	// Rain leaves wet, shiny runs between the dirt
	ROUGHNESS = mix(clamp(orm.g * (0.55 + 0.75 * dirt), 0.12, 1.0), 0.07, glass);
	METALLIC = orm.b * 0.7;
	SPECULAR = mix(0.5, 0.75, glass);
	float kit = style == 1.0 || style == 2.0 ? 1.0 : 0.0;
	vec3 room = texture(lights_map, vec3(rooms, kit), -0.4).rgb;
	vec3 spill = textureLod(lights_map, vec3(rooms, kit), 5.0).rgb;
	vec3 lit = room * id.z * 19.0;
	lit /= 1.0 + max(lit.r, max(lit.g, lit.b)) * 0.30; // bright rooms keep their color instead of turning white
	EMISSION = lit * glass * boost + color * (city_glow(at, facing) + spill * id.z * 9.0) + neon_light(at, normal, to_eye, color, 1.0 - ROUGHNESS);
}
