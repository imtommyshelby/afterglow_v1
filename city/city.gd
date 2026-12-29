# The night city. Builds each part, then passes the music on to them every frame.
extends Node3D

const EYE = Vector3(0, 8, 16)
const TARGET = Vector3(0, 5, -40)

var buildings = preload("res://city/buildings.gd").new()
var billboards = preload("res://city/billboards.gd").new()
var traffic = preload("res://city/traffic.gd").new()
var signs = preload("res://city/signs.gd").new()
var rooftop = preload("res://city/rooftop.gd").new()
var dragon = preload("res://city/dragon.gd").new()
var weather = preload("res://city/weather.gd").new()
var soft = 0.0

func _ready():
	billboards.buildings = buildings
	signs.buildings = buildings
	rooftop.buildings = buildings
	for part in [buildings, billboards, traffic, signs, rooftop, dragon, weather]:
		add_child(part)
		part.build()
	var moon = DirectionalLight3D.new()
	moon.light_color = Color(0.3, 0.4, 1.0)
	moon.light_energy = 0.6
	moon.rotation = Vector3(-0.7, 0.5, 0)
	add_child(moon)

func focus():
	return dragon.head.position

func burst():
	weather.burst()

func poster(image):
	billboards.poster(image)

func residents(songs):
	rooftop.residents(songs)

func react(t, bass, high, kick, burning):
	soft = lerpf(soft, high, 0.03)
	buildings.react(soft)
	billboards.react(t, soft)
	traffic.react(t)
	rooftop.react(t, bass, kick)
	dragon.react(t, kick, burning)
	if burning and kick == 1.0:
		burst()
