shader_type spatial;
render_mode skip_vertex_transform;
// Building walls. The surface comes from facades modelled in Blender, the lit rooms from a second picture.
// COLOR.r x 8 = style (office, homes, works, louvre), COLOR.g = 0 looked after, 1 a ruin
// INSTANCE_CUSTOM: random, tint, window brightness, size of one window cell
#include "res://shaders/city.gdshaderinc"
#include "res://shaders/music.gdshaderinc"
uniform sampler2DArray color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray lights_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rooms_deep = 60.0; // metres within which you can look into the rooms. 0 turns it off
uniform float curve = 0.0; // radius, for round walls
uniform vec4 solo = vec4(0.0);
varying vec3 local;
varying vec3 at;
varying vec3 facing;
varying vec3 along;
varying float across;
varying float up;
varying flat vec4 id;
varying flat float style;
varying flat float worn;
float dice(vec2 p) {
	return fract(sin(dot(mod(p, 311.0), vec2(12.9898, 78.233))) * 43758.5453);
}

// Looks through a window into a real room: walls, ceiling lamps, shelves, sometimes somebody standing there
vec3 inside(vec2 cells, vec3 look, vec2 metres, vec3 tone, float seed) {
	vec2 rc = vec2(cells.x / 3.0, cells.y);
	vec2 who = floor(rc) + floor(seed * 90.0);
	vec2 p = fract(rc);
	vec3 size = vec3(metres.x * 3.0, metres.y, 4.4);
	vec3 d = look / size;
	d = mix(vec3(0.0001), d, vec3(greaterThan(abs(d), vec3(0.0001))));
	vec3 hit = vec3((step(0.0, d.x) - p.x) / d.x, (step(0.0, d.y) - p.y) / d.y, 1.0 / d.z);
	float t = min(hit.x, min(hit.y, hit.z));
	vec3 h = vec3(p, 0.0) + d * t;
	float luck = dice(who + 3.0);
	float more = dice(who + 11.0);
	vec3 c;
	if (t == hit.z) {
		c = tone * (0.26 + 0.42 * h.y);
		if (luck > 0.45 && h.y < 0.78) { // shelves with things on them
			float row = fract(h.y * 5.0);
			float thing = dice(vec2(floor(h.x * 22.0), floor(h.y * 5.0)) + who);
			c *= row < 0.10 ? 0.45 : (row < 0.35 + 0.55 * thing ? 0.25 + 0.75 * dice(vec2(thing * 91.0, 2.0)) : 0.8);
			c *= mix(vec3(1.0), 0.45 + vec3(thing, fract(thing * 7.0), fract(thing * 13.0)), 0.55 * step(0.10, row));
		} else if (luck < 0.25) { // a door
			c *= abs(h.x - 0.3 - more * 0.4) < 0.11 && h.y < 0.74 ? 0.35 : 1.0;
		} else { // a picture
			c *= abs(h.x - 0.5) < 0.16 && abs(h.y - 0.6) < 0.13 ? 0.45 + more : 1.0;
		}
	} else if (t == hit.y) {
		float tube = smoothstep(0.075, 0.05, abs(h.x - 0.5)) * step(fract(h.z * 2.0), 0.72);
		c = d.y > 0.0 ? tone * (0.42 + 3.2 * tube) : tone * (0.10 + 0.10 * dice(floor(h.xz * vec2(9.0, 7.0)))) ;
	} else {
		c = tone * (0.16 + 0.34 * h.y);
	}
	c *= mix(1.0, 0.72, h.z);
	float half_way = (0.35 + 0.3 * more) / d.z;
	if (half_way < t) {
		vec2 q = p + d.xy * half_way;
		if (q.y < 0.27 && abs(q.x - 0.62) < 0.27) { c *= 0.22; } // a desk
		vec2 body = (q - vec2(0.18 + 0.5 * luck, 0.0)) * size.xy;
		if (more < 0.22 && (length((body - vec2(0.0, 0.95)) / vec2(0.24, 0.62)) < 1.0 || length(body - vec2(0.0, 1.66)) < 0.13)) { c *= 0.10; }
	}
	if (luck > 0.30 && luck < 0.42) { // curtains drawn
		c = tone * (0.42 + 0.14 * sin(p.x * size.x * 26.0)) * (0.8 + 0.3 * p.y);
	} else if (more > 0.72 && p.y > 0.95 - more * 0.55) { // blinds half down
		c = tone * 0.42 * (0.55 + 0.6 * step(0.35, fract(p.y * size.y * 11.0)));
	}
	return c;
}

void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	vec3 size = vec3(length(m[0]), length(m[1]), length(m[2]));
	mat3 turn = mat3(m[0] / size.x, m[1] / size.y, m[2] / size.z);
	vec3 n = normalize(NORMAL / size);
	vec3 t = abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	local = VERTEX * size;
	up = VERTEX.y + 0.5; // 0 at the foot of this building, 1 at its top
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
	float far = length(VERTEX);
	float close = clamp(1.7 - far / 42.0, 0.0, 1.0);
	vec4 grit = vec4(0.5);
	vec2 grit_uv = vec2(x, -at.y) / 2.3;
	vec2 step_x = dFdx(grit_uv);
	vec2 step_y = dFdy(grit_uv);
	if (close > 0.0) {
		grit = textureGrad(concrete_map, grit_uv, step_x, step_y);
	}
	vec2 lean = vec2(grit.r * 2.0 - 1.0, 1.0 - grit.g * 2.0) * close * (1.0 - glass) * wall;
	color *= mix(1.0, 0.30 + 1.25 * grit.a, close * (1.0 - glass));
	// Corners near the ground stay dark and dirty
	float foot = mix(1.0, 0.45 + 0.55 * smoothstep(0.0, 1.8, at.y), wall);
	color *= foot;
	ALBEDO = color;
	vec3 bump = mix(vec3(0.5, 0.5, 1.0), texture(normal_map, vec3(uv, style)).rgb, wall);
	NORMAL_MAP = bump;
	bump.xy = (bump.xy * 2.0 - 1.0) * 1.2 + lean * 0.7;
	NORMAL_MAP = vec3(bump.xy * 0.42 + 0.5, bump.z);
	vec3 normal = normalize(along * bump.x + vec3(0.0, 1.0, 0.0) * bump.y + facing * sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.05)));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	NORMAL_MAP_DEPTH = 1.2;
	// Rain leaves wet, shiny runs between the dirt
	ROUGHNESS = mix(clamp(orm.g * (0.55 + 0.75 * dirt) * mix(1.0, 0.55 + 0.65 * grit.b, close), 0.12, 1.0), 0.05, glass);
	METALLIC = orm.b * 0.7;
	SPECULAR = mix(0.5, 0.75, glass);
	float kit = style == 1.0 || style == 2.0 ? 1.0 : 0.0;
	vec3 room = texture(lights_map, vec3(rooms, kit), -0.4).rgb;
	vec3 spill = textureLod(lights_map, vec3(rooms, kit), 5.0).rgb;
	if (far < rooms_deep && glass > 0.05 && curve == 0.0) {
		// Close enough to look inside. The far away picture says which lamps are on and what color they are
		vec3 tone_in = textureLod(lights_map, vec3((floor(vec2(cells.x + floor(id.x * 640.0), -cells.y + floor(id.y * 640.0))) + 0.5) / 64.0, kit), 4.6).rgb;
		vec3 look = vec3(-dot(to_eye, along), -to_eye.y, max(dot(to_eye, facing), 0.04));
		room = mix(inside(cells, look, vec2(1.3, 3.2) * id.w, tone_in * 1.5, id.x), room, smoothstep(rooms_deep * 0.6, rooms_deep, far));
	}
	vec3 lit = room * id.z * 13.0;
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
	// Mids are the job of the windows: every tower is an equalizer. Each column of rooms lights up as high as the music goes
	float ring = drop_wave(at);
	if (pulse.w > 0.0 && glass > 0.02) {
		float bar = music.y * (0.42 + 0.72 * dice(vec2(floor(cells.x / 5.0), floor(id.x * 97.0)))) + 0.05 * sin(music_at.w * 0.7854 + cells.x * 0.12 + id.y * 40.0);
		float floors = floor(cells.y) * 3.2 * id.w;
		float here = up + (floors - at.y) / max(at.y / max(up, 0.02), 8.0);
		float below = smoothstep(0.03, -0.03, here - bar);
		float cap = smoothstep(0.05, 0.0, abs(here - bar + 0.02)) * music.y;
		lit *= mix(1.0, mix(0.16, 1.45, below) + cap * 1.4, pulse.w);
		// Below the bar even dark rooms glow a little, from cool at the foot to hot at the top
		vec3 hot = mix(mix(vec3(0.03, 0.42, 0.62), vec3(0.30, 0.10, 0.75), step(0.5, id.y)), vec3(0.95, 0.08, 0.42), smoothstep(0.15, 0.95, here));
		float pane = 0.55 + 0.45 * dice(floor(cells) + floor(id.x * 50.0));
		lit += hot * pane * (below * 1.05 + cap * 1.9) * music.y * music.w * pulse.w;
	}
	lit += ring * (lit * 2.0 + vec3(0.15, 0.85, 1.10) * glass * 1.6);
	// Glass shows the neon across the street, most of all at a flat angle
	float sheen = 0.05 + 0.95 * pow(1.0 - clamp(dot(facing, to_eye), 0.0, 1.0), 5.0);
	vec3 across_street = neon_mirror(at, reflect(-to_eye, normalize(facing + along * lean.x * 0.02)), 16.0) * glass * sheen * step(far, 160.0);
	EMISSION = across_street + lit * glass * boost * (1.0 - sheen * 0.7) + color * (city_glow(at, facing) + spill * id.z * 9.0) + neon_light(at, normal, to_eye, color, 1.0 - ROUGHNESS);
}
