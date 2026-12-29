# Flying cars.
extends "res://city/part.gd"

var cars = []

func build():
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

func react(t):
	for car in cars:
		car.position.x = wrapf(car.get_meta("x") + t * car.get_meta("speed"), -70.0, 70.0)
