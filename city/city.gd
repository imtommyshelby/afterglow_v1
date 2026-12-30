# The night city. Builds each part, then passes your position and the music on to them every frame.
extends Node3D

const Layout = preload("res://city/layout.gd")

var world = preload("res://city/world.gd").new()
var traffic = preload("res://city/traffic.gd").new()
var balcony = preload("res://city/balcony.gd").new()
var dragon = preload("res://city/dragon.gd").new()
var people = preload("res://city/people.gd").new()
var tram = preload("res://city/tram.gd").new()
var residents = preload("res://city/residents.gd").new()
var ground = preload("res://city/shade.gd").new()
var lamps = preload("res://city/lamps.gd").new()
var weather = preload("res://city/weather.gd").new()
var soft = 0.0
var own_shadows = func(): return []   # explorer.gd: you and the parked cars
var songs = {}           # what memory.gd remembers, and which day it is
var today = 0

func _ready():
	lamps.world = world
	residents.people = people
	residents.tram = tram
	residents.balcony = balcony
	for part in [world, traffic, balcony, dragon, people, tram, residents, ground, lamps, weather]:
		add_child(part)
		part.build()
	world.map.looks.append_array(people.looks)
	balcony.street_look = world.street_look
	world.map.looks.append_array(dragon.looks)
	for l in people.looks + dragon.looks:
		l.set_shader_parameter("light_map", world.map.get_texture())
	residents.invent(songs)
	world.plan.ruins = residents.ruins(songs, today)
	world.follow(Layout.EYE, true)
	residents.settle(songs, today)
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

# A song begins
func song_started(key, day, high):
	today = day
	residents.settle(songs, today, key, high)
	world.rebuild(residents.ruins(songs, today))

func react(t, delta, bass, high, kick, burning, you, eye, ahead):
	soft = lerpf(soft, high, 0.03)
	world.follow(you)
	world.react(bass, soft, kick)
	ground.begin()
	traffic.react(t, you, eye, ground)
	lamps.react(delta, you)
	balcony.follow(eye)
	balcony.react(bass, kick)
	weather.follow(eye)
	people.react(t, delta, bass, kick, you, ground, burning)
	tram.react(delta)
	residents.react(t, delta, you, ground)
	people.finish()
	for spot in own_shadows.call():
		ground.spot(spot[0], spot[1], spot[2], 0.9)
	ground.end()
	dragon.react(t, kick, burning, you, eye, ahead)
	if burning and kick == 1.0:
		burst()
