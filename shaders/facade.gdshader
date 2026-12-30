shader_type spatial;
render_mode skip_vertex_transform;
// Building walls. The surface comes from facades modelled in Blender, the lit rooms from a second picture.
// COLOR.r x 8 = style (office, homes, works, louvre), COLOR.g = 0 looked after, 1 a ruin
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
varying flat float worn;
float dice(vec2 p) {
	return fract(sin(dot(mod(p, 311.0), vec2(12.9898, 78.233))) * 43758.5453);
}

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
	worn = solo.w > 0.0 ? 0.0 : COLOR.g;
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
	if (worn > 0.01) {
		// Dark rooms, broken panes, soot, moss, and whole floors torn open
		float room_luck = dice(floor(cells) + floor(id.x * 90.0));
		float gone = step(room_luck, worn * 1.05);
		lit *= (1.0 - gone) * (1.0 - worn * 0.6);
		spill *= 1.0 - worn;
		float broken = glass * step(room_luck, worn * 0.7);
		float patches = texture(noise_map, vec2(x * 0.013 + id.x * 5.0, at.y * 0.017)).r;
		float drips = streaks(vec2(x * 1.7 + id.x * 90.0, at.y * 1.3));
		color = mix(color, color * 0.35 + vec3(0.012, 0.011, 0.010), worn * smoothstep(0.35, 0.65, drips));
		float moss = smoothstep(0.62 - worn * 0.22, 0.74 - worn * 0.22, patches * 0.5 + drips * 0.6) * worn * wall;
		color = mix(color, vec3(0.016, 0.034, 0.012) * (0.3 + 1.2 * drips), moss * 0.8);
		float hole = smoothstep(0.735 - worn * 0.13, 0.745 - worn * 0.13, patches) * wall * step(0.35, worn);
		float slab = step(fract(at.y / 3.2), 0.13);
		color = mix(color, mix(vec3(0.006), vec3(0.11, 0.105, 0.095), slab), hole);
		color = mix(color, vec3(0.006), broken);
		glass *= 1.0 - broken;
		lit *= 1.0 - hole;
		ALBEDO = color;
		ROUGHNESS = mix(ROUGHNESS, 0.95, max(max(broken, hole), moss));
		METALLIC *= 1.0 - worn;
	}
	EMISSION = lit * glass * boost + color * (city_glow(at, facing) + spill * id.z * 9.0) + neon_light(at, normal, to_eye, color, 1.0 - ROUGHNESS);
}
