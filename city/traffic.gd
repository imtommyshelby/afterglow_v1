# Flying cars.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const REACH = 260.0
var cars = []

func build():
	for i in 26:
		var car = Node3D.new()
		add_child(car)
		var speed = randf_range(9.0, 24.0) * (-1 if i % 2 else 1)
		box(Vector3.ZERO, Vector3(4.8, 1.1, 2.1), mat(Color(0.02, 0.02, 0.04), 0.0, 0.9, 0.2), car)
		for dz in [-0.7, 0.7]:
			box(Vector3(-2.4 * sign(speed), 0.1, dz), Vector3(0.2, 0.3, 0.6), mat(Color(1.0, 0.05, 0.05), 6.0), car)
		var far = randf_range(70.0, 260.0)
		car.position = Layout.spot(0.5, randf_range(0.35, 0.85), far)
		car.set_meta("x", randf_range(-REACH, REACH))
		car.set_meta("speed", speed)
		cars.append(car)

func react(t):
	for car in cars:
		car.position.x = wrapf(car.get_meta("x") + t * car.get_meta("speed"), -REACH, REACH)
