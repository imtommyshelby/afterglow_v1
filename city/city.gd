# The night city. Builds each part, then passes the music on to them every frame.
extends Node3D

const Part = preload("res://city/part.gd")
const Layout = preload("res://city/layout.gd")

var buildings = preload("res://city/buildings.gd").new()
var billboards = preload("res://city/billboards.gd").new()
var traffic = preload("res://city/traffic.gd").new()
var signs = preload("res://city/signs.gd").new()
var balcony = preload("res://city/balcony.gd").new()
var ground = preload("res://city/ground.gd").new()
var dragon = preload("res://city/dragon.gd").new()
var weather = preload("res://city/weather.gd").new()
var soft = 0.0

func _ready():
	Part.lamps.clear()
	signs.buildings = buildings
	buildings.clear = billboards.clear
	signs.clear = billboards.clear
	for part in [billboards, buildings, traffic, signs, balcony, dragon, weather, ground]:
		add_child(part)
		part.build()
	var map = preload("res://city/light_map.gd").new()
	add_child(map)
	map.bake(Part.lamps, buildings.looks + [buildings.part_look()])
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
	billboards.poster(image)

func residents(songs):
	balcony.residents(songs)

func react(t, bass, high, kick, burning):
	soft = lerpf(soft, high, 0.03)
	buildings.react(soft)
	billboards.react(t, soft)
	traffic.react(t)
	balcony.react(bass, kick)
	dragon.react(t, kick, burning)
	if burning and kick == 1.0:
		burst()
