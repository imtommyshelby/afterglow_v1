# Builds every tower out of the pieces modelled in Blender: outlines wrapped in detailed facades,
# rooftops with machinery, and pipes, air conditioners and catwalks on the walls close to us.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const STYLES = ["office", "homes", "works", "louvre"]
const SHAFTS = ["shaft_notch", "shaft_chamfer", "shaft_slot", "shaft_step"]
# One facade style for each main building in layout.gd
const HERO_STYLES = [1, 2, 3, 2, 0, 3, 0, 2, 1, 0, 0, 3, 0, 3]
var looks = []
var walls = {}
var parts = {}
var faces = []
var clear = []

func build():
	for s in STYLES:
		looks.append(facade(s))
	for i in Layout.HEROES.size():
		var b = Layout.HEROES[i]
		tower(Layout.spot(b[0], b[1], b[2]), b[3], b[4], deg_to_rad(b[5]), b[6], HERO_STYLES[i])
	var t = Layout.spot(Layout.TERRACE[0], Layout.TERRACE[1], Layout.TERRACE[2])
	block(Vector3(t.x, 0, t.z), Vector3(15, t.y - 0.5, 7), 0.0, 1, 0, Color(0.6, 0.7, 0.7, 1.0))
	fill()
	round_tower()
	walkways()
	cables()
	for key in walls:
		copies(model(SHAFTS[key.y]), looks[key.x], walls[key][0], walls[key][1])
	for key in parts:
		var group = copies(model(key[0]), part_look(), parts[key])
		group.layers = 1 << 18
		group.lod_bias = [1.0, 0.6, 0.35, 0.2][key[1]]

func facade(style):
	var maps = {"noise_map": noise(), "lights_map": load("res://art/facades/lights_%s.png" % ("homes" if style in ["homes", "works"] else "office"))}
	for m in ["color", "normal", "orm"]:
		maps[m + "_map"] = load("res://art/facades/%s_%s.png" % [style, m])
	return shade("facade", maps)

# Pieces are grouped by distance, so far ones can be drawn with fewer triangles
func put(piece, where):
	var far = where.origin.distance_to(Layout.EYE)
	var key = [piece, 0 if far < 80.0 else (1 if far < 150.0 else (2 if far < 260.0 else 3))]
	if not parts.has(key):
		parts[key] = []
	parts[key].append(where)

# One block of a tower. "foot" is the middle of its base.
func block(foot, size, turn, style, shape, id):
	var key = Vector2i(style, shape)
	if not walls.has(key):
		walls[key] = [[], []]
	walls[key][0].append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), foot))
	walls[key][1].append(id)

func tower(top, wide, deep, turn, bright, style):
	var out = Basis(Vector3.UP, turn)
	var far = -top.z
	var cell = 1.0 if far < 60.0 else (0.72 if far < 260.0 else 0.62)
	var id = Color(randf(), randf(), bright, cell)
	var foot = Vector3(top.x, 0, top.z)
	var high = top.y
	var shape = randi() % 4
	var upper = 1.0
	if high > 60.0 and randf() < 0.55:
		# Two stacked blocks, the upper one narrower
		upper = randf_range(0.72, 0.88)
		var split = high * randf_range(0.55, 0.85)
		block(foot, Vector3(wide, split, deep), turn, style, shape, id)
		block(foot + Vector3(0, split, 0), Vector3(wide * upper, high - split, deep * upper), turn, style, randi() % 4, id)
		block(foot + Vector3(0, split - 0.6, 0), Vector3(wide * 1.03, 1.4, deep * 1.03), turn, 3, shape, Color(id.r, id.g, 0.0, cell))
	else:
		block(foot, Vector3(wide, high, deep), turn, style, shape, id)
	# Service floors: dark bands that wrap the tower
	for i in int(high / 55.0):
		if randf() < 0.6:
			var y = randf_range(0.2, 0.9) * high
			block(foot + Vector3(0, y, 0), Vector3(wide * 1.025, 4.5, deep * 1.025), turn, 3, shape, Color(id.b, id.g, 0.1, cell))
	# Side wings in another style break up the outline
	for side in [-1, 1]:
		if randf() < 0.65:
			var w = wide * randf_range(0.18, 0.36)
			var h = high * randf_range(0.55, 0.96)
			var wing = foot + out * Vector3(side * (wide - w * 0.6) * 0.5, 0, deep * 0.08)
			block(wing, Vector3(w, h, deep * 1.02), turn, randi() % 4, randi() % 4, Color(randf(), randf(), bright * 0.8, cell))
	var roof = ["roof_a", "roof_b", "roof_c"].pick_random()
	var tall = clampf((wide + deep) / 24.0, 0.8, 1.9)
	if far < 420.0:
		put(roof, Transform3D(out * Basis.from_scale(Vector3(wide * upper / 12.0, tall, deep * upper / 12.0)), top))
	else:
		block(top, Vector3(wide * upper * 0.6, randf_range(4.0, 12.0), deep * upper * 0.6), turn, 3, shape, Color(id.r, id.g, 0.1, cell))
	faces.append([top + out * Vector3(0, 0, deep * 0.56), turn, wide, top.z])
	faces.append([top + out * Vector3(-sign(top.x) * wide * 0.56, 0, 0), turn - sign(top.x) * PI / 2.0, deep, top.z])
	if far < 250.0:
		for face in 2:
			dress(top, out if face == 0 else out * Basis(Vector3.UP, -sign(top.x) * PI / 2.0), wide if face == 0 else deep, deep if face == 0 else wide, style)

# Fixes real pipes, machines and catwalks to one wall. Only for towers close enough to see them.
func dress(top, out, wide, deep, style):
	var low = Layout.EYE.y - (-top.z) * 0.5
	var hang = func(piece, x, y, s = 1.0):
		if y > low and y < top.y - 2.0:
			put(piece, Transform3D(out.scaled_local(Vector3.ONE * s), Vector3(top.x, y, top.z) + out * Vector3(x, 0, deep * 0.515)))
	for run in randi_range(1, 2):
		var x = randf_range(-0.42, 0.42) * wide
		var from = randf_range(max(low, 0.0), top.y * 0.8)
		for i in randi_range(2, 7):
			hang.call("pipes", x, from + i * 12.0)
	if style == 1 or style == 2:
		for run in 3:
			var x = randf_range(-0.44, 0.44) * wide
			var from = randf_range(low, top.y - 12.0)
			for i in randi_range(1, 5):
				hang.call("aircon", x, from + i * 7.7)
	for i in 4:
		hang.call("catwalk", randf_range(-0.3, 0.3) * max(0.0, wide - 12.0), randf_range(low, top.y - 6.0))
	for i in 2:
		hang.call("vent", randf_range(-0.35, 0.35) * wide, randf_range(low, top.y - 8.0), randf_range(0.7, 1.2))
	if wide > 13.0 and randf() < 0.6:
		put("fins", Transform3D(out * Basis.from_scale(Vector3(wide / 12.6, 1.3, 1.3)), Vector3(top.x, top.y - 4.6, top.z) + out * Vector3(0, 0, deep * 0.505)))

# Everything the main pieces leave empty, from the low roofs below us to the hazy skyline
func fill():
	# count, nearest, farthest, highest v, lowest v, width, window brightness
	var layers = [
		[64, 70.0, 205.0, 0.80, 1.08, 14.0, 0.7],
		[95, 225.0, 420.0, 0.44, 0.80, 21.0, 0.8],
		[120, 420.0, 900.0, 0.24, 0.60, 36.0, 1.0],
		[120, 900.0, 1900.0, 0.28, 0.56, 70.0, 1.2],
	]
	for l in layers:
		for i in l[0]:
			var far = randf_range(l[1], l[2])
			var u = randf_range(-0.12, 1.12)
			var v = randf_range(l[3], l[4])
			var wide = l[5] * randf_range(0.6, 1.4)
			if Layout.covers(clear, u, v - Layout.down(18.0, far), far - wide, Layout.across(wide * 0.8, far), true):
				continue
			var top = Layout.spot(u, v, far)
			top.y = max(top.y, randf_range(12.0, 30.0))
			var style = [1, 1, 2, 2, 0, 3].pick_random() if far < 420.0 else [0, 0, 3, 3, 1].pick_random()
			tower(top, wide, l[5] * randf_range(0.6, 1.4), randf_range(-0.35, 0.35), l[6] * randf_range(0.25, 1.0), style)

func round_tower():
	var r = Layout.ROUND
	var top = Layout.spot(r.u, r.v, r.far)
	put("round_top", Transform3D(Basis(), top - Vector3(0, 82, 0)))
	var body = CylinderMesh.new()
	body.top_radius = 9.6
	body.bottom_radius = 9.6
	body.height = top.y - 81.0
	body.radial_segments = 72
	body.rings = 1
	body.cap_bottom = false
	var glass = facade("louvre")
	glass.set_shader_parameter("curve", 9.6)
	glass.set_shader_parameter("solo", Vector4(0.31, 0.2, 2.2, 0.5))
	add_mesh(body, Vector3(top.x, body.height / 2.0, top.z), glass)
	looks.append(glass)
	for i in 5:
		var ring = TorusMesh.new()
		ring.inner_radius = 9.5
		ring.outer_radius = 10.5
		ring.rings = 72
		var shape = add_mesh(ring, Vector3(top.x, top.y - 92.0 - i * 9.0, top.z), mat(Color(0.05, 0.055, 0.065), 0.0, 0.7, 0.35))
		shape.scale.y = 1.6
	words("テ\nラ\nタ\nワ\n｜", Vector3(top.x, top.y - 103.0, top.z + 13.0), TEAL, 8.0)

func walkways():
	var links = [
		[Vector2(0.10, 0.60), 100.0, Vector2(0.31, 0.58), 158.0, 1.0],
		[Vector2(0.31, 0.72), 158.0, Vector2(0.45, 0.70), 214.0, 1.1],
		[Vector2(0.46, 0.80), 214.0, Vector2(0.74, 0.78), 156.0, 1.2],
		[Vector2(0.55, 0.50), 330.0, Vector2(0.90, 0.47), 260.0, 1.5],
	]
	for l in links:
		bridge(Layout.spot(l[0].x, l[0].y, l[1]), Layout.spot(l[2].x, l[2].y, l[3]), l[4])
	# The curved bridge on the right
	var last = null
	for i in 11:
		var k = i / 10.0
		var here = Layout.spot(0.79 + k * 0.32, 0.70 + sin(k * PI) * 0.05, 118.0 - k * 22.0)
		if last:
			bridge(last, here, 1.2)
		last = here

func bridge(a, b, big):
	var count = max(1, roundi(a.distance_to(b) / (10.0 * big)))
	var x = (b - a).normalized()
	var z = x.cross(Vector3.UP).normalized()
	var turn = Basis(x, z.cross(x), z)
	for i in count:
		var long = a.distance_to(b) / count
		put("bridge", Transform3D(turn.scaled_local(Vector3(long / 10.0, big, big)), a.lerp(b, (i + 0.5) / count)))

# Sagging cables strung between the closer buildings
func cables():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for i in 26:
		var u = randf_range(0.0, 0.95)
		var far = randf_range(60.0, 190.0)
		var a = Layout.spot(u, randf_range(0.45, 0.95), far)
		var b = Layout.spot(u + randf_range(0.06, 0.2), randf_range(0.45, 0.95), far + randf_range(-25.0, 25.0))
		for n in randi_range(1, 4):
			var last = a
			for k in range(1, 17):
				var p = a.lerp(b, k / 16.0) - Vector3(0, sin(k / 16.0 * PI) * (5.0 + n * 0.9), 0)
				st.add_vertex(last)
				st.add_vertex(p)
				last = p
	var dark = mat(Color(0.01, 0.012, 0.016))
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_mesh(st.commit(), Vector3.ZERO, dark)

func react(high):
	for m in looks:
		m.set_shader_parameter("boost", 0.85 + high * 0.5)
