shader_type spatial;
render_mode unshaded;
#include "res://shaders/music.gdshaderinc"
// Giant LED screens. INSTANCE_CUSTOM: which picture, brightness. COLOR.r: 1 = a face drawn in lines of light on a tower
uniform sampler2DArray art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 id;
varying flat vec2 metres;
varying flat float lines;
varying vec3 facing;
varying vec3 at;
void vertex() {
	id = INSTANCE_CUSTOM;
	lines = COLOR.r;
	metres = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = UV;
	if (lines > 0.5) {
		uv = vec2(0.5) + (UV - 0.5) * vec2(0.80, 0.62) - vec2(0.0, 0.10);
	}
	vec3 c = texture(art, vec3(uv, id.x)).rgb;
	vec2 led = UV * metres * 9.0;
	float px = max(fwidth(led.x), fwidth(led.y));
	vec2 dots = smoothstep(0.5, 0.22, abs(fract(led) - 0.5));
	float close = clamp(1.0 - px * 1.6, 0.0, 1.0);
	c *= mix(0.72, 0.30 + 1.0 * dots.x * dots.y, close);
	// A slow bright bar rolls down the panel
	c *= 1.0 + 0.10 * smoothstep(0.90, 1.0, sin(UV.y * 5.0 - TIME * 0.7 + id.x));
	vec3 look = normalize(CAMERA_POSITION_WORLD - at);
	c *= 0.55 + 0.45 * smoothstep(0.0, 0.6, dot(look, facing));
	float power = 1.75;
	if (lines > 0.5) {
		float grey = pow(dot(c, vec3(0.35, 0.45, 0.2)) * 1.35, 1.5);
		float row = UV.y * metres.y * 0.8;
		float r = smoothstep(0.55, 0.15, abs(fract(row) - 0.5));
		float bars = mix(r, 0.5, clamp(fwidth(row) * 1.2, 0.0, 1.0));
		c = mix(vec3(0.62, 0.06, 1.0), vec3(0.12, 0.30, 1.0), smoothstep(0.35, 0.8, UV.x)) * (grey * 2.4 + 0.10) * (0.25 + bars);
		power = 2.4;
	}
	// Highs glitter on the screens: small lights that swell and fade, each at its own moment
	vec2 grid = UV * metres * 1.1;
	vec3 luck = fract(sin(vec3(dot(floor(grid), vec2(12.99, 78.23)), dot(floor(grid), vec2(39.35, 11.14)), dot(floor(grid), vec2(73.16, 52.24))) + id.x) * 43758.55);
	float spark = pow(max(sin(TIME * (1.5 + luck.x * 2.5) + luck.y * 6.28), 0.0), 12.0) * step(0.80, luck.z) * smoothstep(0.42, 0.05, length(fract(grid) - 0.5));
	float energy = mix(0.85, 0.34 + 0.45 * music.w + 0.22 * music.z, pulse.w);
	ALBEDO = c * power * id.y * energy * (1.0 + drop_wave(at) * 0.8) + mix(vec3(0.5, 0.9, 1.0), vec3(1.0, 0.6, 0.9), luck.x) * spark * music.z * music.z * pulse.w * 3.2 * id.y;
}
