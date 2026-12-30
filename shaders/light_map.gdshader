shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Runs whenever you have moved a little. Adds up every fixed neon light for each point of a 3D grid over the city.
// The grid is stored as 64 flat slices (8 x 8). Left half: color. Right half: main direction of the light.
uniform vec4 lights[200]; // position, reach
uniform vec4 colors[200]; // color x energy
uniform int count = 0;
uniform vec3 corner;
uniform vec3 size;
void fragment() {
	bool direction = UV.x >= 0.5;
	vec2 grid = vec2(fract(UV.x * 2.0) * 8.0, UV.y * 8.0);
	vec2 inside = fract(grid);
	float slice = floor(grid.x) + floor(grid.y) * 8.0;
	vec3 at = corner + vec3(inside, slice / 63.0) * size;
	vec3 total = vec3(0.0);
	vec3 way = vec3(0.0);
	float power = 0.0;
	for (int i = 0; i < count; i++) {
		vec3 to = lights[i].xyz - at;
		float d = length(to);
		float edge = max(1.0 - pow(d / lights[i].w, 4.0), 0.0);
		// Softened close to the lamp, so nothing burns out
		vec3 c = colors[i].rgb * edge * edge / pow(max(d, min(lights[i].w * 0.12, 9.0)), 1.3);
		float p = dot(c, vec3(0.3, 0.5, 0.2));
		total += c;
		way += to / max(d, 0.01) * p;
		power += p;
	}
	COLOR = vec4(direction ? way / max(power, 0.0001) * 0.5 + 0.5 : total, 1.0);
}
