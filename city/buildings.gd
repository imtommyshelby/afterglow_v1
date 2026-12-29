# Towers, their lit windows, and the elevated walkway.
extends "res://city/part.gd"

var walls = []
var neons = []
var faces = []

func _init():
	for c in [TEAL, Color(0.35, 0.55, 1.0), PINK]:
		walls.append(shade("windows", {"tint": c}))
	for c in [TEAL, PINK, VIOLET, AMBER]:
		neons.append(neon(c))

func build():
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
	box(Vector3(0, -7, -55), Vector3(110, 0.8, 3), mat(Color(0.03, 0.03, 0.06), 0.0, 0.8, 0.3))
	box(Vector3(0, -6.5, -53.4), Vector3(110, 0.1, 0.1), neons[0])
	words("NIGHT OWL LOUNGE  夜更かし", Vector3(-12, -5.2, -53.2), PINK, 1.3)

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

func react(high):
	for m in walls:
		m.set_shader_parameter("boost", 0.8 + high)
