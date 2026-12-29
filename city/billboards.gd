# Big screens, the pictures shown on them, and the spinning hologram rings.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
var screens = []
# Places no roof or sign may cover: the round tower's name, then every screen
var clear = [[0.452, 0.60, 220.0, 0.03, 0.30]]
var rings = []
var posters = 0

func build():
	billboard(0.303, 0.44, 150.0, Vector2(12, 27), 8.0, "麺屋\nNEON NOODLE", VIOLET, PINK)
	billboard(0.557, 0.425, 212.0, Vector2(27, 44), -4.0, "月の伝説\nMOON LEGENDS", PINK, VIOLET)
	billboard(0.735, 0.33, 163.0, Vector2(16, 24), -24.0, "KOI & CRANE\nRAMEN", Color(0.2, 0.0, 0.1), PINK)
	billboard(0.735, 0.675, 150.0, Vector2(32, 13), -6.0, "HOLO-SKIN LABS", Color(0.25, 0.0, 0.2), Color(1.0, 0.35, 0.4))
	billboard(0.905, 0.735, 100.0, Vector2(25, 7), -8.0, "KITSUNE SECURITY", Color(0.0, 0.1, 0.4), TEAL)
	billboard(0.945, 0.35, 124.0, Vector2(22, 14), -12.0, "龍神 SYNTH", PINK, AMBER)
	billboard(0.055, 0.73, 36.5, Vector2(8, 7), 14.0, "夜更かし TV", TEAL, VIOLET)
	words("K\nU\nR\nO\nG\nA\nN\nE", Layout.spot(0.207, 0.40, 127.0), TEAL, 5.0)
	words("夜\n光\n繁\n華\n街\n電\n脳\n横\n丁", Layout.spot(0.676, 0.20, 166.0), Color(0.3, 1.0, 0.8), 6.5).rotation.y = -0.42
	for v in [0.12, 0.28]:
		glow(self, Layout.spot(0.676, v, 158.0), Color(0.2, 1.0, 0.8), 70.0, 60.0)
	glow(self, Layout.spot(0.207, 0.40, 119.0), TEAL, 50.0, 50.0)
	glow(self, Layout.spot(0.452, 0.66, 200.0), TEAL, 50.0, 50.0)
	for i in 3:
		var t = TorusMesh.new()
		t.inner_radius = 9.0 + i * 3.5
		t.outer_radius = t.inner_radius + 0.4
		rings.append(add_mesh(t, Layout.spot(0.83, 0.17, 250.0), neon(TEAL)))
	for i in screens.size():
		var file = "user://poster%d.png" % i
		if FileAccess.file_exists(file):
			show_art(i, Image.load_from_file(file))

func billboard(u, v, far, size, turn, title, a, b):
	clear.append([u, v, far, Layout.across(size.x / 2.0, far), Layout.down(size.y / 2.0, far)])
	var node = Node3D.new()
	add_child(node)
	node.position = Layout.spot(u, v, far)
	node.rotation.y = deg_to_rad(turn)
	var quad = QuadMesh.new()
	quad.size = size
	var m = shade("screen", {"a": a, "b": b, "metres": size})
	screens.append(m)
	box(Vector3(0, 0, -0.5), Vector3(size.x + 0.8, size.y + 0.8, 0.8), mat(Color(0.02, 0.02, 0.03), 0.0, 0.6, 0.4), node)
	add_mesh(quad, Vector3.ZERO, m, node)
	words(title, Vector3(0, -size.y * 0.38, 0.4), Color.WHITE, min(size.x * 0.085, size.y * 0.24), node)
	# The screen lights the wall, the rain and the mist in front of it
	var reach = max(size.x, size.y)
	var shine = a.lerp(b, 0.6)
	glow(node, Vector3(0, 0, reach * 0.42), shine, reach * 3.0, reach * 2.6)

func show_art(i, image):
	screens[i].set_shader_parameter("art", ImageTexture.create_from_image(image))
	screens[i].set_shader_parameter("has_art", 1.0)

func poster(image):
	var i = posters % screens.size()
	image.save_png("user://poster%d.png" % i)
	show_art(i, image)
	posters += 1

func react(t, high):
	for m in screens:
		m.set_shader_parameter("energy", 0.8 + high * 0.35)
	for i in rings.size():
		rings[i].rotation = Vector3(t * 0.3 * (i + 1), t * 0.2, i)
