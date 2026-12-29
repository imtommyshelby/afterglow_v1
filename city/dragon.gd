# The dragon: its body, how it flies, and its fire.
extends "res://city/part.gd"

var head
var skin
var breath
var breath_light
var swoop = 0.0
var segments = []
var legs = []
var whiskers = []

const Layout = preload("res://city/layout.gd")

func build():
	position = Layout.EYE
	scale = Vector3.ONE * 2.0
	skin = shade("dragon_skin")
	var horn = mat(Color(0.12, 0.05, 0.3), 0.0, 0.9, 0.2)
	var fin = mat(Color(0.10, 0.06, 0.22), 0.1, 0.6, 0.3)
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

func path(t):
	return Vector3(10.0 + sin(t * 0.22) * 24.0, 14.0 + sin(t * 0.5) * 2.5, -64.0 + cos(t * 0.22) * 14.0)

func react(t, kick, burning):
	swoop = move_toward(swoop, 1.0 if burning else 0.0, 0.01)
	head.position = path(t).lerp(Vector3(1.0, 1.5, -14.0), smoothstep(0.0, 1.0, swoop))
	var aim = Vector3(sin(t * 1.2) * 3.0 - 7.0, -3.0, -4.0) if burning else path(t + 0.5).lerp(Vector3.ZERO, 0.03)
	if not head.position.is_equal_approx(aim):
		head.look_at(to_global(aim))
	var front = head.position
	for i in segments.size():
		var seg = segments[i]
		var gap = 1.3 * (1.0 - i / 90.0)
		var wave = Vector3(0.06, 0.04 + sin(t * 3.0 - i * 0.3) * 0.08, -0.06)
		seg.position = front + (seg.position - front).normalized() * gap + wave
		var dir = front - seg.position
		if dir.length() > 0.01 and abs(dir.normalized().y) < 0.98:
			seg.look_at(to_global(front))
		front = seg.position
	for w in whiskers:
		var k = w[2]
		w[0].position = Vector3(w[1] * (0.3 + k * 0.14), -0.2 - k * 0.05 + sin(t * 4.0 - k * 0.5) * 0.02 * k, -1.7 + k * k * 0.012)
	for i in legs.size():
		legs[i].rotation.x = sin(t * 2.0 + i) * 0.3
	skin.set_shader_parameter("glow", 0.7 + kick * 0.8)
	breath.emitting = burning
	breath_light.light_energy = move_toward(breath_light.light_energy, 8.0 if burning else 0.0, 0.4)
