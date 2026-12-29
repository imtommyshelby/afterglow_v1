extends Node3D

const PINK = Color(1.0, 0.2, 0.55)
const TEAL = Color(0.15, 0.85, 1.0)
const AMBER = Color(1.0, 0.65, 0.25)
const VIOLET = Color(0.55, 0.2, 1.0)

const WINDOWS = """
shader_type spatial;
uniform vec3 tint : source_color;
uniform float boost = 1.0;
varying vec3 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = vec2((w.x + w.z) * 3.2, w.y * 2.6);
	vec2 f = fract(g);
	float on = step(0.35, h(vec2(floor(g.y), floor(g.x / 14.0))));
	float lit = step(0.55, h(floor(g))) * on * step(0.15, f.x) * step(f.x, 0.85) * step(0.35, f.y) * step(f.y, 0.65);
	float far = clamp(fwidth(g.y) - 0.3, 0.0, 1.0);
	float ledge = step(0.94, fract(w.y * 0.22));
	vec3 col = mix(vec3(1.0, 0.72, 0.45), tint, step(0.5, h(floor(g / vec2(14.0, 6.0)) + 7.0)));
	ALBEDO = vec3(0.03, 0.045, 0.09);
	METALLIC = 0.5;
	ROUGHNESS = 0.3;
	EMISSION = (col * mix(lit, 0.08, far) * 0.9 + tint * ledge * 0.15) * boost;
}
"""

const SCREEN = """
shader_type spatial;
render_mode unshaded;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform sampler2D art : source_color;
uniform float has_art = 0.0;
uniform float energy = 1.0;
void fragment() {
	float sun = step(length((UV - vec2(0.5, 0.42)) * vec2(1.0, 1.2)), 0.3);
	float bands = step(0.3, fract(UV.y * 11.0 - TIME * 0.15));
	vec3 c = mix(a, b, UV.y) * 0.4 + b * sun * (0.3 + 0.6 * bands);
	c += vec3(step(0.92, UV.y) * step(0.5, fract(UV.x * 9.0 - TIME * 0.4)));
	c = mix(c, texture(art, UV).rgb, has_art);
	ALBEDO = c * (0.85 + 0.15 * step(0.5, fract(UV.y * 90.0))) * energy * 1.4;
}
"""

const PANEL = """
shader_type spatial;
render_mode unshaded;
varying vec4 tint;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { tint = COLOR; }
void fragment() {
	float aspect = fwidth(UV.y) / max(fwidth(UV.x), 0.00001);
	vec2 cell = UV * floor(vec2(clamp(aspect * 2.0, 1.0, 8.0), clamp(2.0 / aspect, 1.0, 12.0)));
	vec2 f = fract(cell);
	float glyph = step(0.45, h(floor(cell * 5.0) + tint.rg * 31.0)) * step(0.18, f.x) * step(f.x, 0.82) * step(0.15, f.y) * step(f.y, 0.85);
	float border = step(min(min(UV.x, 1.0 - UV.x) / fwidth(UV.x), min(UV.y, 1.0 - UV.y) / fwidth(UV.y)), 1.5);
	ALBEDO = tint.rgb * (0.12 + glyph * tint.a * 1.3 + border * 1.8);
}
"""

const SKIN = """
shader_type spatial;
uniform float glow = 1.0;
void fragment() {
	vec2 uv = UV * vec2(22.0, 12.0);
	uv.x += step(1.0, mod(uv.y, 2.0)) * 0.5;
	float edge = smoothstep(0.35, 0.55, length(fract(uv) - vec2(0.5, 0.25)));
	float line = step(0.93, fract(UV.x * 6.0 + 0.15 * step(0.5, fract(UV.y * 7.0))));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.12, 0.2, 0.6), vec3(0.02, 0.02, 0.14), edge);
	METALLIC = 0.35;
	ROUGHNESS = 0.3;
	EMISSION = mix(vec3(0.0, 0.7, 1.0), vec3(1.0, 0.08, 0.6), step(0.5, fract(UV.x * 3.0))) * line * glow * 1.4 + vec3(0.15, 0.2, 0.9) * rim * 0.8 + ALBEDO * 0.25;
}
"""

var eye = Vector3(0, 4.5, 12)
var target = Vector3(0, 6, -30)
var deck = Vector3(0, 0, 5)
var faces = []
var posters = 0
var portraits = {}
var kana
var head
var breath
var breath_light
var fireworks
var town
var skin
var drum
var swoop = 0.0
var soft = 0.0
var segments = []
var legs = []
var whiskers = []
var crowd = []
var cars = []
var rings = []
var screens = []
var walls = []
var neons = []

func mat(color, emit = 0.0, metal = 0.0, rough = 0.8):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m

func shade(code, params = {}):
	var s = Shader.new()
	s.code = code
	var m = ShaderMaterial.new()
	m.shader = s
	for key in params:
		m.set_shader_parameter(key, params[key])
	return m

func add_mesh(mesh, at, material, parent = null):
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = at
	(parent if parent else self).add_child(n)
	return n

func box(at, size, material, parent = null):
	var m = BoxMesh.new()
	m.size = size
	return add_mesh(m, at, material, parent)

func ball(at, radius, material, parent = null):
	var m = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return add_mesh(m, at, material, parent)

func cyl(at, top, bottom, height, material, parent = null):
	var m = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	return add_mesh(m, at, material, parent)

func spike(parent, at, dir, length, width, material):
	var d = dir.normalized()
	var n = cyl(at + d * length * 0.5, 0.0, width, length, material, parent)
	n.quaternion = Quaternion(Vector3.UP, d)
	return n

func lamp(at, color, energy, reach, parent = null):
	var l = OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	(parent if parent else self).add_child(l)
	return l

func words(text, at, color, size, parent = null):
	var l = Label3D.new()
	if not kana:
		kana = SystemFont.new()
		kana.font_names = PackedStringArray(["Hiragino Sans", "Noto Sans CJK JP", "Yu Gothic"])
	l.font = kana
	l.text = text
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = color.lightened(0.35)
	l.position = at
	(parent if parent else self).add_child(l)
	return l

func _ready():
	for c in [TEAL, Color(0.35, 0.55, 1.0), PINK]:
		walls.append(shade(WINDOWS, {"tint": c}))
	for c in [TEAL, PINK, VIOLET, AMBER]:
		neons.append(mat(c, 2.5))
	city()
	rooftop()
	dragon()
	weather()

func tower(x, z, top, w):
	var h = top + 70.0
	faces.append([Vector3(x, top, z), Vector3(0, 0, 1), w])
	if abs(x) > 14.0 and z > -50.0:
		faces.append([Vector3(x, top, z), Vector3(-sign(x), 0, 0), w])
	box(Vector3(x, top - h / 2.0, z), Vector3(w, h, w), walls.pick_random())
	box(Vector3(x, top + 1.0, z), Vector3(w * 0.5, 2.0, w * 0.5), walls.pick_random())
	box(Vector3(x, top + 4.0, z), Vector3(0.12, 5.0, 0.12), neons.pick_random())
	for dx in [-0.5, 0.5]:
		box(Vector3(x + w * dx, top - h / 2.0, z + w * 0.5), Vector3(0.3, h, 0.3), mat(Color(0.02, 0.03, 0.06), 0.0, 0.8, 0.3))
	if randf() < 0.3:
		ball(Vector3(x, top + 6.6, z), 0.15, mat(Color(1.0, 0.05, 0.05), 6.0))
	var side = -0.5 if randf() < 0.5 else 0.5
	box(Vector3(x + w * side, top - 14.0, z + w * 0.51), Vector3(0.2, randf_range(8.0, 26.0), 0.2), neons.pick_random())
	if randf() < 0.3 and z > -100.0:
		var word = ["ネオン横丁", "らーめん", "夜市場", "電脳街", "龍神会", "月光酒場"].pick_random()
		words("\n".join(word.split("")), Vector3(x, top - 10.0, z + w * 0.52), [TEAL, PINK, AMBER].pick_random(), 1.6)

func billboard(at, size, title, a, b):
	var w = size.x + 1.0
	tower(at.x, at.z - w / 2.0 - 0.3, at.y + size.y / 2.0 + 1.0, w)
	var quad = QuadMesh.new()
	quad.size = size
	var m = shade(SCREEN, {"a": a, "b": b})
	screens.append(m)
	add_mesh(quad, at, m)
	words(title, at + Vector3(0, -size.y * 0.42, 0.4), Color.WHITE, size.x * 0.12)

func city():
	for i in 170:
		var x = randf_range(-95.0, 95.0)
		var z = randf_range(-160.0, -50.0)
		var top = randf_range(-20.0, 4.0) if abs(x) < 14.0 else randf_range(-5.0, 55.0)
		tower(x, z, top, randf_range(4.0, 9.0))
	for i in 9:
		for side in [-1, 1]:
			tower(side * randf_range(17.0, 30.0), 8.0 - i * 6.0, randf_range(6.0, 42.0), randf_range(5.0, 8.0))
	for i in 24:
		cyl(Vector3(-5, -32.0 + i * 1.9, -66), 4.2, 4.2, 0.9, walls[0])
		cyl(Vector3(-5, -31.0 + i * 1.9, -66), 3.0, 3.0, 1.0, walls[2])
	words("テ\nラ\nタ\nワ\nー", Vector3(-5, 0, -61.5), TEAL, 2.4)
	billboard(Vector3(-17, 9, -46), Vector2(8, 13), "麺屋\nNEON NOODLE", VIOLET, PINK)
	billboard(Vector3(8, 13, -64), Vector2(10, 15), "月の伝説\nMOON LEGENDS", PINK, VIOLET)
	portraits[0] = figure("sora", Vector3(-17, 9.8, -45.7), 11.0)
	portraits[1] = figure("mei", Vector3(8, 14.0, -63.7), 13.0)
	billboard(Vector3(19, 17, -58), Vector2(7, 10), "KOI & CRANE\nRAMEN", Color(0.2, 0.0, 0.1), PINK)
	billboard(Vector3(13, -4, -48), Vector2(10, 6), "HOLO-SKIN LABS", Color(0.25, 0.0, 0.2), Color(1.0, 0.35, 0.4))
	tower(-26, -54, 26, 6)
	words("K\nU\nR\nO\nG\nA\nN\nE", Vector3(-26, 13, -50.6), TEAL, 1.9)
	billboard(Vector3(21, 3, -43), Vector2(11, 6), "KITSUNE SECURITY", Color(0.0, 0.1, 0.4), TEAL)
	billboard(Vector3(-32, 22, -74), Vector2(10, 9), "龍神 SYNTH", PINK, AMBER)
	box(Vector3(0, -7, -55), Vector3(110, 0.8, 3), mat(Color(0.03, 0.03, 0.06), 0.0, 0.8, 0.3))
	box(Vector3(0, -6.5, -53.4), Vector3(110, 0.1, 0.1), neons[0])
	words("NIGHT OWL LOUNGE  夜更かし", Vector3(-12, -5.2, -53.2), PINK, 1.3)
	for i in 3:
		var t = TorusMesh.new()
		t.inner_radius = 3.0 + i * 1.3
		t.outer_radius = t.inner_radius + 0.18
		rings.append(add_mesh(t, Vector3(24, 30, -75), neons[0]))
	for i in 18:
		var car = Node3D.new()
		add_child(car)
		var speed = randf_range(5.0, 14.0) * (-1 if i % 2 else 1)
		box(Vector3.ZERO, Vector3(2.4, 0.5, 1.0), mat(Color(0.02, 0.02, 0.04), 0.0, 0.9, 0.2), car)
		for dz in [-0.3, 0.3]:
			box(Vector3(-1.2 * sign(speed), 0, dz), Vector3(0.15, 0.18, 0.3), mat(Color(1.0, 0.05, 0.05), 6.0), car)
		car.position = Vector3(0, randf_range(-6.0, 26.0), randf_range(-58.0, -36.0))
		car.set_meta("x", randf_range(-70.0, 70.0))
		car.set_meta("speed", speed)
		cars.append(car)
	signage()
	for i in screens.size():
		var file = "user://poster%d.png" % i
		if FileAccess.file_exists(file):
			show_art(i, Image.load_from_file(file))
	var moon = DirectionalLight3D.new()
	moon.light_color = Color(0.3, 0.4, 1.0)
	moon.light_energy = 0.6
	moon.rotation = Vector3(-0.7, 0.5, 0)
	add_child(moon)

func person(at, color):
	var body = Node3D.new()
	body.position = at
	add_child(body)
	var dark = mat(Color(0.025, 0.03, 0.06), 0.0, 0.3, 0.35)
	var torso = CapsuleMesh.new()
	torso.radius = 0.28
	torso.height = 1.4
	add_mesh(torso, Vector3(0, 0.7, 0), dark, body)
	ball(Vector3(0, 1.6, 0), 0.22, dark, body)
	if color != null:
		cyl(Vector3(0, 2.15, 0), 0.02, 0.6, 0.35, mat(color.darkened(0.4), 0.25, 0.5, 0.25), body)
		cyl(Vector3(0, 1.8, 0), 0.02, 0.02, 0.7, mat(color, 0.4), body)
	return body

func rooftop():
	eye = Vector3(0, 8, 16)
	target = Vector3(0, 5, -40)
	deck = Vector3(0, -6, -12)
	var wet = mat(Color(0.02, 0.025, 0.05), 0.0, 0.8, 0.15)
	box(Vector3(0, -6.5, -24), Vector3(16, 1, 26), wet)
	box(Vector3(0, -40, -24), Vector3(12, 66, 20), walls[1])
	for side in [-8.0, 8.0]:
		box(Vector3(side, -5.9, -24), Vector3(0.15, 0.15, 26), neons[0])
	var red = mat(Color(1.0, 0.1, 0.2), 1.5)
	for x in [-4.0, 4.0]:
		cyl(Vector3(x, -3.0, -34), 0.3, 0.4, 6.0, red)
	box(Vector3(0, 0.1, -34), Vector3(12, 0.5, 0.7), red)
	box(Vector3(0, -1.0, -34), Vector3(9.5, 0.3, 0.5), red)
	box(Vector3(0, -5.8, -30), Vector3(8, 0.4, 3), mat(Color(0.05, 0.03, 0.09), 0.0, 0.6, 0.25))
	for x in [-2.5, 0.0, 2.5]:
		crowd.append(person(Vector3(x, -5.6, -30), null))
	drum = cyl(Vector3(-2.5, -4.7, -29.3), 0.7, 0.7, 0.6, mat(AMBER, 0.8))
	drum.rotation.x = PI / 2.0
	for i in 16:
		var x = randf_range(1.5, 6.5) * (-1 if i % 2 else 1)
		crowd.insert(0, person(Vector3(x, -6, randf_range(-27.0, -14.0)), [PINK, TEAL, VIOLET][i % 3]))
	box(Vector3(8, 1.0, 3), Vector3(9, 0.4, 7), wet)
	box(Vector3(8, 2.5, -0.5), Vector3(9, 0.08, 0.08), neons[0])
	box(Vector3(3.5, 2.5, 3), Vector3(0.08, 0.08, 7), neons[0])
	for i in 8:
		box(Vector3(3.5 + i * 1.28, 1.85, -0.5), Vector3(0.06, 1.3, 0.06), neons[0])
	figure("sora", Vector3(5.2, 3.0, 0.4), 3.6)
	figure("mei", Vector3(7.6, 3.0, 1.2), 3.6)
	lamp(Vector3(0, -1, -28), PINK, 5.0, 16.0)
	lamp(Vector3(6, 4, 2), TEAL, 2.0, 9.0)

func figure(file, at, height):
	var sprite = Sprite3D.new()
	sprite.texture = load("res://art/%s.svg" % file)
	sprite.pixel_size = height / 1440.0
	sprite.position = at
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	add_child(sprite)
	return sprite

func show_art(i, image):
	if portraits.has(i):
		portraits[i].hide()
	screens[i].set_shader_parameter("art", ImageTexture.create_from_image(image))
	screens[i].set_shader_parameter("has_art", 1.0)

func poster(image, file = ""):
	if screens.is_empty():
		return false
	var i = posters % screens.size()
	image.save_png("user://poster%d.png" % i)
	show_art(i, image)
	posters += 1
	return true

func signage():
	var colors = [TEAL, TEAL, PINK, VIOLET, AMBER, Color(0.25, 0.5, 1.0), Color(0.2, 1.0, 0.6), Color(1.0, 0.15, 0.1)]
	var spots = []
	var list = ["ラーメン", "酒場", "電脳", "寿司", "夢幻", "薬局", "雷神", "ホテル", "銭湯", "花火", "NOODLE", "SYNTH", "KOI", "NEKO24"]
	var near = faces.filter(func(f): return f[0].z > -100.0)
	for i in 900:
		var f = near.pick_random()
		var n = f[1]
		var side = Vector3(n.z, 0, -n.x)
		var tall = randf() < 0.6
		var size = Vector2(randf_range(0.5, 1.0), randf_range(2.0, 6.0)) if tall else Vector2(randf_range(1.5, 4.0), randf_range(0.5, 1.5))
		var at = f[0] + n * (f[2] * 0.5 + 0.2) + side * randf_range(-0.45, 0.45) * f[2] - Vector3(0, randf_range(1.0, 45.0), 0)
		var yaw = atan2(n.x, n.z)
		var color = colors.pick_random()
		var named = i % 5 == 0
		color.a = 0.0 if named else 1.0
		spots.append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, size.y, 1)), at), color])
		if named:
			var word = list.pick_random()
			var high = min(size.x * 0.85, size.y / word.length() * 0.75) if tall else min(size.y * 0.7, size.x / word.length())
			var label = words("\n".join(word.split("")) if tall else word, at + n * 0.1, color, high)
			label.rotation.y = yaw
	var quad = QuadMesh.new()
	quad.material = shade(PANEL)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	for k in spots.size():
		mm.set_instance_transform(k, spots[k][0])
		mm.set_instance_color(k, spots[k][1])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
	for y in [4.0, -18.0]:
		box(Vector3(0, y, -72), Vector3(130, 0.9, 3), mat(Color(0.03, 0.03, 0.07), 0.0, 0.8, 0.3))
		box(Vector3(0, y + 0.6, -70.4), Vector3(130, 0.12, 0.12), neons[1 if y > 0 else 2])

func dragon():
	skin = shade(SKIN)
	var horn = mat(Color(0.12, 0.05, 0.3), 0.0, 0.9, 0.2)
	var fin = mat(VIOLET, 0.8, 0.6, 0.3)
	var red = mat(Color(1.0, 0.08, 0.03), 8.0)
	for i in 70:
		var r = 2.4 * (1.0 - i / 80.0)
		var seg = Node3D.new()
		seg.position = path(0.0) + Vector3(i * 0.6, i * 0.4, -i * 0.6)
		add_child(seg)
		ball(Vector3.ZERO, r, skin, seg).scale = Vector3(1.0, 0.95, 1.3)
		spike(seg, Vector3(0, r * 0.8, 0), Vector3(0, 1, 0.8), r * 1.3, r * 0.22, fin if i % 2 else horn)
		if i % 6 == 3:
			for side in [-1, 1]:
				var glyph = words(["龍", "雷", "夢", "未"].pick_random(), Vector3(side * r * 1.04, 0, 0), Color(1.0, 0.2, 0.1), r * 0.7, seg)
				glyph.rotation.y = side * PI / 2.0
		if i == 9 or i == 34:
			for side in [-1, 1]:
				var leg = Node3D.new()
				leg.position = Vector3(side * r * 0.8, -r * 0.3, 0)
				seg.add_child(leg)
				leg.scale = Vector3.ONE * 1.6
				spike(leg, Vector3.ZERO, Vector3(side, -0.7, 0), 2.0, 0.55, skin)
				ball(Vector3(side * 1.2, -0.85, 0), 0.38, skin, leg)
				spike(leg, Vector3(side * 1.2, -0.85, 0), Vector3(side * 0.2, -1, -0.5), 1.6, 0.35, skin)
				for k in [-1, 0, 1]:
					spike(leg, Vector3(side * 1.4, -2.1, -0.6), Vector3(k * 0.5, -0.6, -1), 0.8, 0.14, horn)
				legs.append(leg)
		segments.append(seg)
	head = Node3D.new()
	head.position = path(0.0)
	add_child(head)
	var skull = Node3D.new()
	skull.scale = Vector3.ONE * 3.6
	head.add_child(skull)
	ball(Vector3(0, 0.1, 0), 0.8, skin, skull).scale = Vector3(1.1, 0.85, 1.1)
	ball(Vector3(0, -0.05, -1.0), 0.5, skin, skull).scale = Vector3(0.95, 0.7, 1.8)
	ball(Vector3(0, -0.55, -0.85), 0.35, skin, skull).scale = Vector3(1.0, 0.45, 2.2)
	for side in [-1, 1]:
		ball(Vector3(side * 0.42, 0.28, -0.7), 0.13, red, skull)
		spike(skull, Vector3(side * 0.2, 0.42, -0.85), Vector3(side, 0.35, 0.9), 0.9, 0.17, horn)
		spike(skull, Vector3(side * 0.45, 0.55, 0.1), Vector3(side * 0.4, 0.8, 0.5), 1.1, 0.2, horn)
		spike(skull, Vector3(side * 0.88, 1.4, 0.65), Vector3(side * 0.15, 0.5, 1), 1.2, 0.11, horn)
		ball(Vector3(side * 0.18, 0.08, -1.82), 0.1, horn, skull)
		for k in 5:
			spike(skull, Vector3(side * 0.3, -0.25, -0.7 - k * 0.22), Vector3(0, -1, 0), 0.22, 0.05, mat(Color(0.7, 0.75, 0.9), 0.0, 0.3, 0.3))
		for k in 16:
			whiskers.append([ball(Vector3.ZERO, 0.055 - k * 0.0025, fin, skull), side, k])
	for k in 26:
		var a = lerp(-2.6, 2.6, k / 25.0)
		spike(skull, Vector3(sin(a) * 0.75, cos(a) * 0.55, 0.3), Vector3(sin(a), cos(a), 1.0), 0.8 + 0.6 * (k % 2), 0.13, fin if k % 3 else horn)
	words("龍\n神", Vector3(0, 0.78, -0.35), Color(1.0, 0.2, 0.1), 0.25, skull).rotation.x = -1.2
	lamp(Vector3(0, 1.0, -4.2), Color(1.0, 0.1, 0.1), 3.0, 10.0, head)
	lamp(Vector3(5, 5, -2), Color(0.3, 0.5, 1.0), 6.0, 20.0, head)
	breath = flame(1.6, 900, 1.0, 11.0, 20.0, 2.0, [Color(1, 0.95, 0.6), Color(1, 0.4, 0.05, 0.8), Color(0.5, 0.02, 0.0, 0.0)])
	breath.position = Vector3(0, -1.0, -7.0)
	head.add_child(breath)
	breath_light = lamp(Vector3(0, 0, -8), Color(1.0, 0.45, 0.1), 0.0, 25.0, head)

func soft_dot():
	var g = Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var tex = GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex

func flame(size, amount, life, spread, speed, gravity, colors):
	var m = mat(Color(2.5, 2.0, 1.5))
	m.albedo_texture = soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	var quad = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = m
	var ramp = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray(colors)
	var tex = GradientTexture1D.new()
	tex.gradient = ramp
	var pm = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, -1)
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.6
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, gravity, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	pm.color_ramp = tex
	var p = GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.process_material = pm
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-50, -30, -50), Vector3(100, 60, 100))
	p.emitting = false
	return p

func weather():
	var drop = BoxMesh.new()
	drop.size = Vector3(0.012, 0.6, 0.012)
	var water = mat(Color(0.55, 0.7, 1.0, 0.14))
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = water
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 0.5, 40)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 1.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3.ZERO
	var rain = GPUParticles3D.new()
	rain.amount = 3000
	rain.lifetime = 1.1
	rain.preprocess = 1.5
	rain.position = Vector3(0, 22, -20)
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.visibility_aabb = AABB(Vector3(-40, -40, -50), Vector3(80, 50, 100))
	add_child(rain)
	fireworks = flame(0.35, 260, 1.6, 180.0, 9.0, -4.0, [Color.WHITE, TEAL, Color(1, 0.2, 0.5, 0)])
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	add_child(fireworks)

func path(t):
	return Vector3(8.0 + sin(t * 0.35) * 7.0, 13.0 + sin(t * 0.8) * 2.0, -14.0 + cos(t * 0.35) * 6.0)

func focus():
	return head.position

func burst():
	if not fireworks.emitting:
		fireworks.position = Vector3(randf_range(-12.0, 12.0), randf_range(12.0, 20.0), -34.0)
		fireworks.restart()

func residents(songs):
	if town:
		town.queue_free()
	town = Node3D.new()
	add_child(town)
	var i = 0
	for s in songs.values().slice(-24):
		var plays = 0
		for n in s.plays.values():
			plays += n
		var one = person(deck + Vector3((-1 if i % 2 else 1) * (2.0 + i % 4), 0, -i * 0.7), AMBER)
		one.reparent(town)
		one.scale = Vector3.ONE * (1.0 + min(plays, 10) * 0.08)
		words(s.title.left(24), Vector3(0, 2.7, 0), Color.WHITE, 0.4, one).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		i += 1

func react(t, bass, mid, high, kick, burning):
	swoop = move_toward(swoop, 1.0 if burning else 0.0, 0.01)
	soft = lerpf(soft, high, 0.03)
	head.position = path(t).lerp(Vector3(2.0, 8.0, -6.0), smoothstep(0.0, 1.0, swoop))
	var aim = Vector3(sin(t * 1.2) * 5.0, 2.0, 6.0) if burning else path(t + 0.5).lerp(Vector3(0, 6, 12), 0.35)
	if not head.position.is_equal_approx(aim):
		head.look_at(aim)
	var front = head.position
	for i in segments.size():
		var seg = segments[i]
		var gap = 1.3 * (1.0 - i / 90.0)
		var wave = Vector3(0.06, 0.04 + sin(t * 3.0 - i * 0.3) * 0.08, -0.06)
		seg.position = front + (seg.position - front).normalized() * gap + wave
		var dir = front - seg.position
		if dir.length() > 0.01 and abs(dir.normalized().y) < 0.98:
			seg.look_at(front)
		front = seg.position
	for w in whiskers:
		var k = w[2]
		w[0].position = Vector3(w[1] * (0.3 + k * 0.14), -0.2 - k * 0.05 + sin(t * 4.0 - k * 0.5) * 0.02 * k, -1.7 + k * k * 0.012)
	for i in legs.size():
		legs[i].rotation.x = sin(t * 2.0 + i) * 0.3
	skin.set_shader_parameter("glow", 0.7 + kick * 0.8)
	breath.emitting = burning
	breath_light.light_energy = move_toward(breath_light.light_energy, 8.0 if burning else 0.0, 0.4)
	if burning and kick == 1.0:
		burst()
	for m in screens:
		m.set_shader_parameter("energy", 0.8 + soft * 0.35)
	for m in walls:
		m.set_shader_parameter("boost", 0.8 + soft)
	for i in rings.size():
		rings[i].rotation = Vector3(t * 0.3 * (i + 1), t * 0.2, i)
	for car in cars:
		car.position.x = wrapf(car.get_meta("x") + t * car.get_meta("speed"), -70.0, 70.0)
	for i in crowd.size() - 3:
		crowd[i].position.y = deck.y + abs(sin(t * 5.0 + i)) * bass * 0.18
	for i in 3:
		crowd[crowd.size() - 3 + i].position.y = deck.y + 0.4 + kick * 0.15
	drum.scale = Vector3.ONE * (1.0 + kick * 0.25)
