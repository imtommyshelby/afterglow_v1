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
var beams = preload("res://city/beams.gd").new()
var flow = 0.0           # time for cars and the dragon, which runs faster in the big parts of a song
var wave = 9999.0        # metres that the light of the last drop has travelled
var wave_from = Vector3.ZERO
var own_shadows = func(): return []   # explorer.gd: you and the parked cars
var songs = {}           # what memory.gd remembers, and which day it is
var today = 0

func _ready():
	lamps.world = world
	residents.people = people
	residents.tram = tram
	residents.balcony = balcony
	for part in [world, traffic, balcony, dragon, people, tram, residents, ground, lamps, weather, beams]:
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

# A drop lands: a wave of light runs out through the city from where you are
func drop(from):
	wave = 0.0
	wave_from = from

# hush = 1 just before a drop: the whole city holds its breath
func react(t, delta, ear, hush, burning, you, eye, ahead):
	var push = 1.0 + (pace(ear) - 1.0) * (1.0 - hush)
	flow += delta * push * (1.0 - hush * 0.75)
	wave += delta * 130.0
	var fresh = clampf(1.0 - wave / 800.0, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("music", Vector4(ear.bass, ear.mids, ear.highs, ear.energy))
	RenderingServer.global_shader_parameter_set("pulse", Vector4(ear.kick, wave, fresh, ear.awake))
	RenderingServer.global_shader_parameter_set("music_at", Vector4(wave_from.x, wave_from.y, wave_from.z, fposmod(ear.clock, 64.0)))
	world.follow(you)
	world.react(ear.energy * ear.awake)
	ground.begin()
	traffic.react(flow, you, eye, ground)
	lamps.react(delta, you)
	balcony.follow(eye)
	balcony.react(ear)
	weather.follow(eye)
	weather.react(ear)
	beams.react(delta, ear, eye)
	people.react(t, delta, ear, you, ground, burning)
	tram.react(delta)
	residents.react(t, delta, you, ground)
	people.finish()
	for spot in own_shadows.call():
		ground.spot(spot[0], spot[1], spot[2], 0.9)
	ground.end()
	dragon.react(flow, ear.kick * lerpf(1.0, 0.4 + 0.6 * ear.energy, ear.awake), burning, you, eye, ahead)
	if burning and ear.beat:
		burst()

# How fast cars and the dragon move: slow in calm parts, quick in big ones
func pace(ear):
	return lerpf(1.0, 0.55 + 0.85 * ear.energy, ear.awake)
