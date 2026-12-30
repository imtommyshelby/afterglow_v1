shader_type spatial;
render_mode unshaded;
// Every neon sign, from one picture. INSTANCE_CUSTOM: which sign, brightness, 1 = plain line of light
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float beat = 0.0;
uniform float energy = 1.0;
varying flat vec4 id;
varying flat vec3 plain;
varying flat vec3 tint;
void vertex() {
	id = INSTANCE_CUSTOM;
	plain = NORMAL;
	tint = COLOR.rgb;
}
void fragment() {
	float n = id.x;
	vec4 cell = n < 32.0 ? vec4(mod(n, 16.0) * 256.0, floor(n / 16.0) * 1024.0, 256.0, 1024.0)
		: n < 80.0 ? vec4(mod(n - 32.0, 8.0) * 512.0, 2048.0 + floor((n - 32.0) / 8.0) * 256.0, 512.0, 256.0)
		: vec4(mod(n - 80.0, 16.0) * 256.0, 3584.0 + floor((n - 80.0) / 16.0) * 256.0, 256.0, 256.0);
	vec2 uv = UV;
	// BoxMesh packs its six sides into one square: unpack the front and back
	if (abs(plain.z) > 0.5) {
		uv = vec2(fract(UV.x * 3.0), fract(UV.y * 2.0));
	}
	vec3 c = textureGrad(signs, (cell.xy + clamp(uv, 0.004, 0.996) * cell.zw) / 4096.0, dFdx(UV) * vec2(3.0, 2.0) * cell.zw / 4096.0, dFdy(UV) * vec2(3.0, 2.0) * cell.zw / 4096.0).rgb;
	float seed = fract(n * 0.377 + id.y * 7.13);
	// One tube in nine is tired: it dims slowly and never flashes
	float tired = seed > 0.89 ? 0.62 + 0.38 * smoothstep(-0.2, 0.4, sin(TIME * (0.7 + seed)) + 0.5 * sin(TIME * 1.9)) : 1.0;
	float live = 1.0 + beat * (seed < 0.5 ? 0.45 : 0.1);
	ALBEDO = abs(plain.z) > 0.5 ? pow(c, vec3(1.35)) * id.y * 2.9 * tired * energy * live : vec3(0.02, 0.022, 0.028);
	if (id.z > 0.5) { // a plain line of light
		ALBEDO = tint * tint * id.y * 1.9 * energy * live;
	}
}
