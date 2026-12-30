# The street lamps nearest to you give real light with real shadows. All other lamps are only in the light map.
extends "res://city/part.gd"

var world                # knows where the lamp posts are
var lights = []
var most = 2
var wait = 0.0

func build():
	for i in 4:
		var l = SpotLight3D.new()
		l.rotation.x = -PI / 2.0
		l.spot_range = 13.0
		l.spot_angle = 66.0
		l.spot_angle_attenuation = 0.7
		l.spot_attenuation = 0.9
		l.light_color = Color(0.80, 0.93, 1.0)
		l.light_size = 0.12
		l.light_volumetric_fog_energy = 1.6
		l.shadow_enabled = true
		l.shadow_caster_mask = SHADOWS   # people, cars and poles, not whole buildings
		l.shadow_bias = 0.04
		l.shadow_blur = 1.6
		l.light_energy = 0.0
		l.visible = false
		l.set_meta("on", false)
		add_child(l)
		lights.append(l)

func react(delta, you):
	wait -= delta
	if wait <= 0.0:
		wait = 0.3
		var near = []
		if you.y < 40.0 and most > 0:
			near = world.posts_near(you).slice(0, most)
		for l in lights:
			l.set_meta("on", near.has(l.position))
			if near.has(l.position):
				near.erase(l.position)
		for place in near:
			for l in lights:
				if not l.visible:
					l.position = place
					l.visible = true
					l.set_meta("on", true)
					break
	for l in lights:
		l.light_energy = move_toward(l.light_energy, 5.0 if l.get_meta("on") else 0.0, delta * 9.0)
		if l.light_energy <= 0.0 and not l.get_meta("on"):
			l.visible = false
