# The night city. Builds each part, then passes your position and the music on to them every frame.
extends Node3D

const Layout = preload("res://city/layout.gd")

var world = preload("res://city/world.gd").new()
var traffic = preload("res://city/traffic.gd").new()
var balcony = preload("res://city/balcony.gd").new()
var dragon = preload("res://city/dragon.gd").new()
var people = preload("res://city/people.gd").new()
var weather = preload("res://city/weather.gd").new()
var soft = 0.0

func _ready():
	for part in [world, traffic, balcony, dragon, people, weather]:
		add_child(part)
		part.build()
	world.map.looks.append_array(people.looks)
	balcony.street_look = world.street_look
	world.map.looks.append_array(dragon.looks)
	for l in people.looks + dragon.looks:
		l.set_shader_parameter("light_map", world.map.get_texture())
	people.light = world.map
	world.follow(Layout.EYE, true)
	var moon = DirectionalLight3D.new()
	moon.light_color = Color(0.35, 0.6, 0.8)
	moon.light_energy = 0.12
	moon.light_volumetric_fog_energy = 0.0
	moon.rotation = Vector3(-0.7, 0.5, 0)
	add_child(moon)

func focus():
	return dragon.head.global_position

func reflections(share):
	balcony.reflections(share)

func burst():
	weather.burst()

func poster(image):
	world.poster(image)

func residents(songs):
	people.settle(songs)

func react(t, delta, bass, high, kick, burning, you, eye, ahead):
	soft = lerpf(soft, high, 0.03)
	world.follow(you)
	world.react(bass, soft, kick)
	traffic.react(t, you)
	balcony.follow(eye)
	balcony.react(bass, kick)
	weather.follow(eye)
	people.react(t, delta, bass, kick, you)
	dragon.react(t, kick, burning, you, eye, ahead)
	if burning and kick == 1.0:
		burst()
