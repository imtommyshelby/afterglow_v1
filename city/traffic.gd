# Flying cars.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const REACH = 260.0
var cars = []

func build():
	for i in 26:
		var car = MeshInstance3D.new()
		car.mesh = model("car")
		car.material_override = part_look()
		add_child(car)
		var speed = randf_range(9.0, 24.0) * (-1 if i % 2 else 1)
		car.rotation.y = PI if speed < 0.0 else 0.0
		var far = randf_range(70.0, 260.0)
		car.position = Layout.spot(0.5, randf_range(0.35, 0.85), far)
		car.set_meta("x", randf_range(-REACH, REACH))
		car.set_meta("speed", speed)
		cars.append(car)

func react(t):
	for car in cars:
		car.position.x = wrapf(car.get_meta("x") + t * car.get_meta("speed"), -REACH, REACH)
