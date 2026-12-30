# Cars: some drive on the street, most fly in lanes above the avenues. They always stay near you.
extends "res://city/part.gd"

const Plan = preload("res://city/plan.gd")
const REACH = 340.0
var cars = []
var drawn
var close                # the detailed model, for cars near you
var most = 110
const CLOSE = 26

func build():
	drawn = copies(model("car"), part_look(), range(110).map(func(_i): return Transform3D()))
	drawn.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 900, 2e5))
	close = copies(model("car_near"), part_look(), range(CLOSE).map(func(_i): return Transform3D()))
	close.custom_aabb = drawn.custom_aabb
	close.layers |= SHADOWS
	for i in 110:
		var air = i > 34
		# across: runs east-west. road: which road from the middle. lane: metres from its centre line
		var way = 1 if i % 2 else -1
		cars.append({"across": randf() < 0.5, "road": randi_range(-1, 1) * 3 if air or randf() < 0.75 else [-2, -1, 1, 2].pick_random(), "way": way, "air": air,
			"lane": way * (randf_range(1.5, 7.0) if air else [3.2, 9.0].pick_random()), "high": [22.0, 34.0, 58.0, 84.0, 122.0].pick_random() + randf_range(-3, 3) if air else 0.18,
			"speed": randf_range(16.0, 34.0) if air else randf_range(8.0, 13.0), "start": randf() * REACH * 2.0})

func react(t, p, eye, ground):
	var here = Plan.block_at(p)
	var few = 0
	var many_ = 0
	for i in most:
		var c = cars[i]
		var axis = 1 if c.across else 0
		var k = snappedi(here[axis], 3) + c.road
		var lane = -c.lane if c.across else c.lane  # Japan drives on the left
		if not Plan.avenue(k):
			lane = c.way * (-2.6 if c.across else 2.6)
		var side = Plan.line(k, axis) + lane
		var middle = p.x if c.across else p.z
		var along = middle + fposmod(c.start + t * c.speed * c.way - middle, REACH * 2.0) - REACH
		var place = Vector3(along, c.high, side) if c.across else Vector3(side, c.high, along)
		var heading = Vector3(c.way, 0, 0) if c.across else Vector3(0, 0, c.way)
		if c.air:
			place.y += sin(t * 0.7 + i) * 0.6
		# The model's nose points along +X
		var turn = Basis(heading, Vector3.UP, heading.cross(Vector3.UP))
		var far = place.distance_to(eye)
		if far < 55.0 and few < CLOSE:
			close.multimesh.set_instance_transform(few, Transform3D(turn, place))
			few += 1
		else:
			drawn.multimesh.set_instance_transform(many_, Transform3D(turn, place))
			many_ += 1
		if not c.air and far < 70.0:
			ground.spot(Vector3(place.x, 0.05, place.z), Vector2(6.2, 3.3), atan2(-heading.z, heading.x), 0.95)
	close.multimesh.visible_instance_count = few
	drawn.multimesh.visible_instance_count = many_
