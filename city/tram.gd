# The street train in front of the balcony tower. It passes now and then, and hurries when a new resident is on board.
extends "res://city/part.gd"

const Plan = preload("res://city/plan.gd")
const STOP = Vector3(14.0, 0.0, Plan.RAIL_Z)
const FAR = 330.0        # it comes out of the mist here
const TOP = 17.0         # metres a second
const BRAKE = 2.2
var train
var ahead = FAR          # metres to the stop, negative once it has left
var speed = 0.0
var rest = 12.0          # seconds until something happens: waiting far away, or standing at the stop
var state = "away"
var guests = []          # what to do when the doors open
var boards = []

func build():
	train = add_mesh(model("tram"), Vector3(0, -50, 0), part_look())
	train.basis = Basis(Vector3.UP, 0.0)
	train.layers = 1
	for side in [-1, 1]:
		var board = words("深夜循環", Vector3(side * 13.98, 2.88, 0), Color(0.05, 0.02, 0.0), 0.24, train)
		board.rotation.y = side * PI / 2.0
		boards.append(board)
	add_mesh(model("stop"), Vector3(24.5, 0.12, -17.0), part_look()).rotation.y = 0.0
	words("電車のりば", Vector3(26.35, 1.62, -17.52), Color(0.02, 0.05, 0.12), 0.13).rotation.y = 0.0
	var sign_ = words("電車のりば", Vector3(24.5, 3.12, -17.0), TEAL, 0.42)
	sign_.double_sided = true
	sign_.rotation.y = PI

# Every song is a train: its name is on the board, and it comes to the stop when the song starts
func show_song(title):
	for b in boards:
		b.text = title.left(26)
		b.font_size = 96 if title.length() < 12 else 64
	expect(func(): pass)

func expect(arrive):
	guests.append(arrive)
	if state == "away":
		rest = 0.0
		ahead = min(ahead, 210.0)

func react(delta):
	if state == "away":
		rest -= delta
		if rest <= 0.0:
			state = "coming"
			speed = TOP
	elif state == "coming":
		# Brakes so that it stands exactly at the stop
		speed = min(TOP, sqrt(2.0 * BRAKE * max(ahead, 0.0)) + 0.15)
		ahead -= speed * delta
		if ahead <= 0.02:
			ahead = 0.0
			state = "stopped"
			rest = 5.0 + guests.size()
			for g in guests:
				g.call()
			guests.clear()
	elif state == "stopped":
		rest -= delta
		if rest <= 0.0:
			state = "leaving"
			speed = 0.0
	elif state == "leaving":
		speed = min(TOP, speed + BRAKE * delta)
		ahead -= speed * delta
		if ahead < -FAR:
			state = "away"
			ahead = FAR if guests.is_empty() else 210.0
			rest = randf_range(35.0, 70.0) if guests.is_empty() else 0.0
	train.visible = state != "away"
	train.position = STOP + Vector3(ahead, 0, 0)
