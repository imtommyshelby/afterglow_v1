# Towers, the round stacked tower, and the walkways between them.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
var glass
var faces = []
var spots = []
var clear = []

func build():
	glass = shade("windows")
	for b in Layout.HEROES:
		var top = Layout.spot(b[0], b[1], b[2])
		tower(top, b[3], b[4], deg_to_rad(b[5]), b[6])
	fill()
	round_tower()
	walkways()
	var cube = BoxMesh.new()
	cube.material = glass
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = cube
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i][0])
		mm.set_instance_custom_data(i, spots[i][1])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)

func block(at, size, turn, bright, look = null):
	var id = look if look else Color(randf(), randf(), bright, 0)
	spots.append([Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size), at), id])

# A tower whose roof sits at "top", with a crown, ledges and an antenna so it is not a plain box
func tower(top, wide, deep, turn, bright):
	var out = Basis(Vector3.UP, turn)
	var id = Color(randf(), randf(), bright, 0)
	block(Vector3(top.x, top.y / 2.0, top.z), Vector3(wide, top.y, deep), turn, bright, id)
	var crown = randf_range(0.5, 0.8)
	block(top + Vector3(0, 2.5, 0), Vector3(wide * crown, 5.0, deep * crown), turn, bright * 0.5, id)
	block(top + out * Vector3(randf_range(-0.2, 0.2) * wide, 9, 0), Vector3(0.35, 14, 0.35), turn, 0.0)
	# Vertical slabs that break up the outline
	for side in [-1, 1]:
		if randf() < 0.6:
			var high = top.y * randf_range(0.7, 0.97)
			block(Vector3(top.x, high / 2.0, top.z) + out * Vector3(side * wide * 0.42, 0, deep * 0.06), Vector3(wide * 0.3, high, deep), turn, bright * 0.7)
	faces.append([Vector3(top.x, top.y, top.z) + out * Vector3(0, 0, deep * 0.57), turn, wide, top.z])
	faces.append([Vector3(top.x, top.y, top.z) + out * Vector3(-sign(top.x) * wide * 0.58, 0, 0), turn - sign(top.x) * PI / 2.0, deep, top.z])

# Everything the main pieces leave empty, from the low roofs below us to the hazy skyline
func fill():
	var layers = [
		[60, 70.0, 205.0, 0.84, 1.08, 13.0, 0.6],
		[90, 225.0, 420.0, 0.46, 0.80, 20.0, 0.8],
		[110, 420.0, 900.0, 0.26, 0.60, 36.0, 1.0],
		[150, 900.0, 1900.0, 0.30, 0.56, 70.0, 1.0],
	]
	for l in layers:
		for i in l[0]:
			var far = randf_range(l[1], l[2])
			var u = randf_range(-0.12, 1.12)
			var v = randf_range(l[3], l[4])
			var wide = l[5] * randf_range(0.6, 1.4)
			if Layout.covers(clear, u, v - Layout.down(17.0, far), far - wide, Layout.across(wide * 0.8, far), true):
				continue
			var top = Layout.spot(u, v, far)
			top.y = max(top.y, randf_range(12.0, 30.0))
			tower(top, wide, l[5] * randf_range(0.6, 1.4), randf_range(-0.35, 0.35), l[6] * randf_range(0.3, 1.0))

func round_tower():
	var r = Layout.ROUND
	var top = Layout.spot(r.u, r.v, r.far)
	var dark = mat(Color(0.015, 0.018, 0.028), 0.0, 0.5, 0.4)
	var dots = shade("dots")
	var rim = mat(Color(1.0, 0.5, 0.2), 1.3)
	cyl(Vector3(top.x, top.y / 2.0, top.z), r.core, r.core, top.y, dark)
	for i in 9:
		var y = top.y - i * 8.6
		var wide = r.ring * (0.94 + 0.08 * (i % 2)) - (2.0 if i == 0 else 0.0)
		cyl(Vector3(top.x, y - 1.4, top.z), wide, wide - 1.6, 2.8, dark)
		cyl(Vector3(top.x, y - 0.35, top.z), wide + 0.08, wide + 0.08, 0.16, rim)
		cyl(Vector3(top.x, y - 1.7, top.z), wide - 0.5, wide - 1.0, 1.1, shade("dots", {"color": Color(1.0, 0.6, 0.35), "amount": 0.35}))
	for i in 26:
		var y = top.y - 84.0 - i * 4.2
		cyl(Vector3(top.x, y, top.z), r.core + 1.2, r.core + 1.2, 2.6, dark)
		if i > 5:
			cyl(Vector3(top.x, y - 1.6, top.z), r.core + 1.3, r.core + 1.3, 1.5, dots)
	words("テ\nラ\nタ\nワ\nー", Vector3(top.x, top.y - 102.0, top.z + r.core + 4.0), TEAL, 8.0)

func walkways():
	var dark = mat(Color(0.02, 0.022, 0.035), 0.0, 0.6, 0.35)
	var links = [
		[Vector2(0.10, 0.60), 100.0, Vector2(0.31, 0.58), 158.0, 4.0],
		[Vector2(0.31, 0.72), 158.0, Vector2(0.45, 0.70), 214.0, 4.0],
		[Vector2(0.46, 0.80), 214.0, Vector2(0.74, 0.78), 156.0, 5.0],
		[Vector2(0.55, 0.50), 330.0, Vector2(0.90, 0.47), 260.0, 5.0],
	]
	for l in links:
		var a = Layout.spot(l[0].x, l[0].y, l[1])
		var b = Layout.spot(l[2].x, l[2].y, l[3])
		bridge(a, b, l[4], dark)
	# The curved bridge on the right
	var last = null
	for i in 15:
		var k = i / 14.0
		var here = Layout.spot(0.80 + k * 0.30, 0.69 + sin(k * PI) * 0.055, 118.0 - k * 22.0)
		if last:
			bridge(last, here, 6.0, dark)
		last = here

func bridge(a, b, wide, dark):
	var node = Node3D.new()
	add_child(node)
	node.look_at_from_position((a + b) / 2.0, b)
	var long = a.distance_to(b) + 0.6
	box(Vector3.ZERO, Vector3(wide, 1.4, long), dark, node)
	box(Vector3(0, 3.6, 0), Vector3(wide, 0.4, long), dark, node)
	for side in [-1, 1]:
		box(Vector3(side * wide * 0.5, 0.85, 0), Vector3(0.14, 0.14, long), mat(TEAL, 1.6), node)

func react(high):
	glass.set_shader_parameter("boost", 0.8 + high)
