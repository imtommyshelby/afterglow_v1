# Big screens, the pictures shown on them, and the spinning hologram rings.
extends "res://city/part.gd"

var buildings
var screens = []
var portraits = {}
var rings = []
var posters = 0

func build():
	billboard(Vector3(-17, 9, -46), Vector2(8, 13), "麺屋\nNEON NOODLE", VIOLET, PINK)
	billboard(Vector3(8, 13, -64), Vector2(10, 15), "月の伝説\nMOON LEGENDS", PINK, VIOLET)
	portraits[0] = figure("sora", Vector3(-17, 9.8, -45.7), 11.0)
	portraits[1] = figure("mei", Vector3(8, 14.0, -63.7), 13.0)
	billboard(Vector3(19, 17, -58), Vector2(7, 10), "KOI & CRANE\nRAMEN", Color(0.2, 0.0, 0.1), PINK)
	billboard(Vector3(13, -4, -48), Vector2(10, 6), "HOLO-SKIN LABS", Color(0.25, 0.0, 0.2), Color(1.0, 0.35, 0.4))
	buildings.tower(-26, -54, 26, 6)
	words("K\nU\nR\nO\nG\nA\nN\nE", Vector3(-26, 13, -50.6), TEAL, 1.9)
	billboard(Vector3(21, 3, -43), Vector2(11, 6), "KITSUNE SECURITY", Color(0.0, 0.1, 0.4), TEAL)
	billboard(Vector3(-32, 22, -74), Vector2(10, 9), "龍神 SYNTH", PINK, AMBER)
	for i in 3:
		var t = TorusMesh.new()
		t.inner_radius = 3.0 + i * 1.3
		t.outer_radius = t.inner_radius + 0.18
		rings.append(add_mesh(t, Vector3(24, 30, -75), neon(TEAL)))
	for i in screens.size():
		var file = "user://poster%d.png" % i
		if FileAccess.file_exists(file):
			show_art(i, Image.load_from_file(file))

func billboard(at, size, title, a, b):
	var w = size.x + 1.0
	buildings.tower(at.x, at.z - w / 2.0 - 0.3, at.y + size.y / 2.0 + 1.0, w)
	var quad = QuadMesh.new()
	quad.size = size
	var m = shade("screen", {"a": a, "b": b})
	screens.append(m)
	add_mesh(quad, at, m)
	words(title, at + Vector3(0, -size.y * 0.42, 0.4), Color.WHITE, size.x * 0.12)

func show_art(i, image):
	if portraits.has(i):
		portraits[i].hide()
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
