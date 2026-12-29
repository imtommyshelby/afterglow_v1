extends "res://worlds/neon_shrine.gd"

var flames
var lamps = []
var dancers = []
var jets = []
var dome
var rise = 0.0

func _ready():
	var plane = PlaneMesh.new()
	plane.size = Vector2(80, 180)
	add_mesh(plane, Vector3(0, 0, -50), mat(Color(0.3, 0.25, 0.23), 0.0, 0.5, 0.08))
	box(Vector3(0, 0.03, -10), Vector3(3, 0.05, 30), mat(Color(0.02, 0.08, 0.14), 0.0, 1.0, 0.02))
	var stone = mat(Color(0.55, 0.22, 0.14))
	var marble = mat(Color(0.85, 0.8, 0.72), 0.0, 0.1, 0.25)
	for side in [-1, 1]:
		for i in 11:
			var z = 4.0 - i * 3.5
			cyl(Vector3(side * 9, 3, z), 0.3, 0.4, 6.0, marble)
			box(Vector3(side * 9, 6.3, z), Vector3(1.2, 0.7, 3.5), stone)
			ball(Vector3(side * 9, 6.9, z), 0.7, marble)
		cyl(Vector3(side * 10.5, 7, -34), 0.5, 0.7, 14.0, marble)
		ball(Vector3(side * 10.5, 14.5, -34), 1.0, marble)
	box(Vector3(0, 4, -36), Vector3(17, 8, 4), marble)
	box(Vector3(0, 2.6, -33.9), Vector3(3.5, 5.2, 0.1), mat(AMBER, 1.5))
	dome = mat(Color(0.95, 0.85, 0.7), 0.15, 0.2, 0.3)
	ball(Vector3(0, 9.5, -36), 4.0, dome)
	cyl(Vector3(0, 14.3, -36), 0.0, 0.3, 2.0, mat(AMBER, 1.0, 1.0, 0.2))
	var dot = SphereMesh.new()
	dot.radius = 0.08
	dot.height = 0.16
	dot.material = mat(AMBER, 4.0)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = 400
	for i in 400:
		lamps.append(Vector3(randf_range(1.8, 8.0) * (-1 if i % 2 else 1), 0.15, randf_range(-28.0, 8.0)))
		mm.set_instance_transform(i, Transform3D(Basis(), lamps[i]))
	flames = MultiMeshInstance3D.new()
	flames.multimesh = mm
	add_child(flames)
	box(Vector3(0, 0.15, -25), Vector3(10, 0.3, 4), mat(Color(0.35, 0.03, 0.08)))
	for x in [-3.5, -1.2, 1.2, 3.5]:
		person(Vector3(x, 0.3, -26), null)
	for x in [-2.5, 0.0, 2.5]:
		var d = person(Vector3(x, 0.3, -23), null)
		cyl(Vector3(0, 0.5, 0), 0.2, 0.85, 1.0, mat(PINK if x else TEAL, 0.5), d)
		box(Vector3(0, 1.3, 0), Vector3(1.3, 0.1, 0.1), mat(AMBER, 0.5), d)
		dancers.append(d)
	for z in [-2.0, -10.0, -18.0]:
		var jet = flame(0.18, 220, 1.5, 7.0, 9.0, -9.8, [Color(0.6, 0.8, 1), Color(0.3, 0.5, 1, 0.6), Color(0.2, 0.3, 1, 0)])
		jet.position = Vector3(0, 0.2, z)
		jet.rotation.x = PI / 2.0
		jet.emitting = true
		add_child(jet)
		jets.append(jet)
	lamp(Vector3(0, 5, -28), AMBER, 4.0, 18.0)
	lamp(Vector3(0, 4, -8), AMBER, 2.0, 16.0)
	lamp(Vector3(0, 14, -22), Color(0.5, 0.6, 1.0), 3.0, 35.0)
	fireworks = flame(0.35, 260, 1.6, 180.0, 9.0, -4.0, [Color.WHITE, AMBER, Color(1, 0.3, 0.1, 0)])
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	add_child(fireworks)

func focus():
	return Vector3(0, 8, -34)

func react(t, bass, mid, high, kick, burning):
	rise = move_toward(rise, 1.0 if burning else 0.0, 0.006)
	for i in lamps.size():
		var up = rise * (2.0 + (i % 17) * 0.6)
		flames.multimesh.set_instance_transform(i, Transform3D(Basis(), lamps[i] + Vector3(0, up, 0)))
	for jet in jets:
		jet.amount_ratio = 0.3 + bass * 0.7
	for d in dancers:
		d.rotation.y += mid * 0.12
		d.position.y = 0.3 + kick * 0.12
	dome.emission_energy_multiplier = 0.15 + kick * 0.4 + high * 0.2
	if burning and kick == 1.0:
		burst()
