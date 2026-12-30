shader_type spatial;
render_mode unshaded;
// Anime shading: flat color, one hard shadow, colored light on both edges
#include "res://shaders/city.gdshaderinc"
#include "res://shaders/wardrobe.gdshaderinc"
#include "res://shaders/people.gdshaderinc"
uniform sampler2D faces : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
const vec3 LEFT[3] = vec3[3](vec3(1.0, 0.05, 0.34), vec3(0.27, 0.07, 1.0), vec3(1.0, 0.20, 0.06));
const vec3 RIGHT[2] = vec3[2](vec3(0.03, 0.70, 1.0), vec3(1.0, 0.52, 0.05));
varying vec3 at;
varying vec3 facing;
varying vec3 local;
varying vec3 round_;
varying flat vec4 id;
varying flat vec4 state;
varying vec4 paint;
// Lowers the eyelids now and then. In the face pictures the lids sit between these two heights
vec2 blink(vec2 uv, float who) {
	float t = fract(TIME * 0.21 + who * 0.37);
	float shut = smoothstep(0.0, 0.012, t) * smoothstep(0.045, 0.026, t);
	float cell = fract(uv.y * 2.0); // 0 at the top of this face
	const float LOW = (180.0 + 25.0) / 320.0;
	const float LASH = (180.0 - 14.0) / 320.0;
	const float TOP = (180.0 - 19.0) / 320.0;
	float lash = mix(LASH, LOW - 0.012, shut);
	float y = cell;
	if (cell > lash && cell < LOW) {
		y = LOW - (LOW - cell) / (LOW - lash) * (LOW - LASH);
	} else if (cell > TOP && cell <= lash) {
		y = TOP + (cell - TOP) / (lash - TOP) * (LASH - TOP);
	}
	return vec2(uv.x, (floor(uv.y * 2.0) + y) * 0.5);
}
void vertex() {
	id = INSTANCE_CUSTOM;
	state = wears(id.w, 7);
	paint = dye(COLOR, UV, id.w);
	if (abs(UV2.x - 5.0) < 0.1 && wears(id.w, 6).a > 0.5 && dot(NORMAL.xz, VERTEX.xz) > 0.0) {
		paint.rgb = wears(id.w, 2).rgb; // the lining only shows on the inside of a coat
	}
	local = NORMAL;
	VERTEX = move(VERTEX, UV2, INSTANCE_CUSTOM, TIME);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	round_ = normalize(mat3(MODEL_MATRIX) * ((VERTEX - vec3(0.0, 1.67 * size, -0.01)) * vec3(1.0, 0.55, 1.0)));
}
void fragment() {
	float seen = state.a > 0.5 ? state.r : 1.0; // arriving residents are drawn in from the feet up
	float fade = state.a > 0.5 ? state.g : 0.0;
	if (worn_away(FRAGCOORD.xy, fade)) {
		discard;
	}
	vec3 left_light = LEFT[int(mod(id.w, 3.0))];
	vec3 right_light = RIGHT[int(mod(id.w * 0.5, 2.0))];
	vec3 base = paint.rgb;
	bool hair = UV.x > 1.5;
	vec4 own_skin = wears(id.w, 6);
	bool flesh = !hair && apart(base, own_skin.a > 0.5 ? own_skin.rgb : was_skin) < 0.03;
	if (UV.x >= 0.0 && UV.x <= 1.0 && local.z > 0.05) {
		vec4 face = texture(faces, blink(UV, id.w));
		vec4 skin = wears(id.w, 6);
		if (skin.a > 0.5) { // shade the cheeks and lips to match, leave the eyes alone
			face.rgb *= mix(skin.rgb / was_skin, vec3(1.0), smoothstep(0.10, 0.32, distance(face.rgb, was_skin)) * step(0.25, face.g + face.b));
		}
		base = mix(base, face.rgb, face.a);
	}
	vec3 n = normalize(facing);
	if (hair) { // light the hair as one soft shape, not as many separate tubes
		n = normalize(mix(n, round_, 0.62));
	}
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	// Which way does most neon come from here, and what color is it?
	vec3 p = clamp((at - map_corner) / map_size, 0.0, 1.0);
	float z = floor(p.z * 63.0 + 0.5);
	vec3 near = map_slice(p.xy, z, 0.0).rgb;
	vec3 way = map_slice(p.xy, z, 1.0).rgb * 2.0 - 1.0;
	float power = dot(near, vec3(0.3, 0.5, 0.2));
	vec3 tint = near / max(max(near.r, max(near.g, near.b)), 0.05);
	vec3 key = normalize(way * 1.2 + vec3(0.25, 0.75, 0.15) + to_eye * 0.55);
	float lit = smoothstep(-0.10, 0.26, dot(n, key) - (hair ? 0.12 : 0.16));
	vec3 shade = base * (flesh ? vec3(0.62, 0.40, 0.50) : vec3(0.36, 0.34, 0.56));
	float bright = 0.26 + 0.66 * clamp(power * 0.9, 0.0, 1.0);
	bright *= mix(0.72, 1.0, smoothstep(0.0, 0.9, at.y - MODEL_MATRIX[3].y)); // less light near the ground
	// Folds and round shapes: a little sky from above, a little darkness from below
	base *= 0.84 + 0.22 * n.y;
	vec3 color = mix(shade, base, lit) * bright * mix(vec3(1.0), tint * 1.25, 0.32);
	if (!hair && !flesh) {
		// Leather and coated cloth shine a little, so black clothes keep their shape
		float gloss = pow(max(dot(n, normalize(key + to_eye)), 0.0), 26.0);
		float broad = pow(max(dot(n, normalize(key + to_eye)), 0.0), 5.0);
		color += (tint * 0.10 * gloss + (tint * 0.007 + base * 0.04) * broad) * (0.4 + bright);
	}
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
		color = paint.rgb * (1.9 + beat * 1.2) * (1.0 - fade * 0.8);
	}
	color = mix(color, vec3(0.10, 0.17, 0.24) * (0.35 + dot(color, vec3(0.6))), fade * 0.8);
	// Arriving: a line of light climbs up the body
	float top = seen * 2.3;
	if (at.y - MODEL_MATRIX[3].y > top) {
		discard;
	}
	color += right_light * 3.0 * smoothstep(top - 0.10, top, at.y - MODEL_MATRIX[3].y) * step(seen, 0.99);
	ALBEDO = color;
}
