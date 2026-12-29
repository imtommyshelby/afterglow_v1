# The rooftop shrine and balcony, the crowd, the drummer, and one visitor per remembered song.
extends "res://city/part.gd"

const DECK = Vector3(0, -6, -12)
var buildings
var drum
var town
var crowd = []

func build():
	var wet = mat(Color(0.02, 0.025, 0.05), 0.0, 0.8, 0.15)
	box(Vector3(0, -6.5, -24), Vector3(16, 1, 26), wet)
	box(Vector3(0, -40, -24), Vector3(12, 66, 20), buildings.walls[1])
	for side in [-8.0, 8.0]:
		box(Vector3(side, -5.9, -24), Vector3(0.15, 0.15, 26), neon(TEAL))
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
	box(Vector3(8, 2.5, -0.5), Vector3(9, 0.08, 0.08), neon(TEAL))
	box(Vector3(3.5, 2.5, 3), Vector3(0.08, 0.08, 7), neon(TEAL))
	for i in 8:
		box(Vector3(3.5 + i * 1.28, 1.85, -0.5), Vector3(0.06, 1.3, 0.06), neon(TEAL))
	figure("sora", Vector3(5.2, 3.0, 0.4), 3.6)
	figure("mei", Vector3(7.6, 3.0, 1.2), 3.6)
	lamp(Vector3(0, -1, -28), PINK, 5.0, 16.0)
	lamp(Vector3(6, 4, 2), TEAL, 2.0, 9.0)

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
		var one = person(DECK + Vector3((-1 if i % 2 else 1) * (2.0 + i % 4), 0, -i * 0.7), AMBER)
		one.reparent(town)
		one.scale = Vector3.ONE * (1.0 + min(plays, 10) * 0.08)
		words(s.title.left(24), Vector3(0, 2.7, 0), Color.WHITE, 0.4, one).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		i += 1

func react(t, bass, kick):
	for i in crowd.size() - 3:
		crowd[i].position.y = DECK.y + abs(sin(t * 5.0 + i)) * bass * 0.18
	for i in 3:
		crowd[crowd.size() - 3 + i].position.y = DECK.y + 0.4 + kick * 0.15
	drum.scale = Vector3.ONE * (1.0 + kick * 0.25)
