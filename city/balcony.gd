# The balcony in front of us: wet floor, railing, light strips, the lone figure,
# and the lower terrace where remembered songs wait until the characters phase.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const CORNERS = [Vector2(4.1, -17.7), Vector2(17.5, -14.6), Vector2(15.2, -11.6), Vector2(1.2, -14.4)]
const GLOW = Color(0.8, 1.0, 0.95)
var mirror
var floor_look
var strips
var town
var terrace

func build():
	var y = Layout.DECK_Y
	var dark = mat(Color(0.02, 0.022, 0.03), 0.0, 0.6, 0.4)
	floor_look = shade("wet_floor")
	slab(y, 0.0, floor_look)
	slab(y - 0.02, 1.1, dark)
	strips = mat(GLOW, 3.0)
	for i in 4:
		var a = at(i, y)
		var b = at((i + 1) % 4, y)
		if i != 1:
			railing(a, b, dark)
		var inward = (at((i + 2) % 4, y) - b).normalized()
		if i == 0 or i == 3:
			rail(a + inward * 0.12 + Vector3(0, 0.08, 0), b + inward * 0.12 + Vector3(0, 0.08, 0), 0.035, strips, true)
			rail(a + inward * 0.12 + Vector3(0, 0.3, 0), b + inward * 0.12 + Vector3(0, 0.3, 0), 0.025, strips, true)
		if i == 2 or i == 3:
			for drop in [0.35, 0.75]:
				rail(a - inward * 0.04 - Vector3(0, drop, 0), b - inward * 0.04 - Vector3(0, drop, 0), 0.045, strips, true)
	# What holds the balcony up
	box(Vector3(13.0, y - 9.0, -14.0), Vector3(12, 16, 3.5), dark)
	for x in [3.5, 8.0, 13.0]:
		lamp(Vector3(x, y + 1.6, -15.2), GLOW, 0.6, 6.0).light_specular = 0.0
	figure_looking_out(Vector3(4.95, y, -16.55))
	reflector(y)
	terrace = Layout.spot(Layout.TERRACE[0], Layout.TERRACE[1], Layout.TERRACE[2])
	box(terrace - Vector3(0, 0.3, 0), Vector3(15.4, 0.6, 7.4), mat(Color(0.16, 0.18, 0.2), 0.0, 0.2, 0.35))
	for x in [-4.5, 4.5]:
		lamp(terrace + Vector3(x, 4.0, 4.5), Color(1.0, 0.75, 0.5), 14.0, 14.0)
	for side in [-1, 1]:
		box(terrace + Vector3(side * 7.4, 0.1, 0), Vector3(0.06, 0.06, 7), mat(TEAL, 0.7))
	box(terrace + Vector3(0, 0.1, 3.45), Vector3(15, 0.06, 0.06), mat(TEAL, 0.7))

func at(i, y):
	return Vector3(CORNERS[i].x, y, CORNERS[i].y)

func slab(y, thick, material):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.add_vertex(at(i, y))
	if thick > 0.0:
		for i in 4:
			var a = at(i, y)
			var b = at((i + 1) % 4, y)
			var down = Vector3(0, -thick, 0)
			st.set_normal((b - a).cross(Vector3.UP).normalized() * -1.0)
			for p in [a, a + down, b, b, a + down, b + down]:
				st.add_vertex(p)
	var m = add_mesh(st.commit(), Vector3.ZERO, material)
	if thick > 0.0:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func rail(a, b, thick, material, gaps = false):
	var long = a.distance_to(b)
	var count = max(1, int(long / 1.8)) if gaps else 1
	for i in count:
		var from = a.lerp(b, float(i) / count)
		var to = a.lerp(b, (i + (0.9 if gaps else 1.0)) / count)
		var m = box((from + to) / 2.0, Vector3(thick, thick, from.distance_to(to)), material)
		m.look_at_from_position(m.position, to)

func railing(a, b, dark):
	for h in [0.45, 0.8, 1.12]:
		rail(a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.05, dark)
	var posts = int(a.distance_to(b) / 1.8)
	for i in posts + 1:
		var p = a.lerp(b, float(i) / posts)
		box(p + Vector3(0, 0.56, 0), Vector3(0.06, 1.12, 0.06), dark)

# A stand-in shape. The real character arrives in the characters step.
func figure_looking_out(p):
	var coat = mat(Color(0.012, 0.012, 0.02), 0.0, 0.0, 0.7)
	var red = mat(Color(0.35, 0.02, 0.03), 0.15, 0.0, 0.6)
	for side in [-1, 1]:
		cyl(p + Vector3(side * 0.1, 0.42, 0), 0.085, 0.065, 0.84, coat)
	cyl(p + Vector3(0, 0.98, 0), 0.17, 0.25, 0.75, coat)
	cyl(p + Vector3(0.13, 0.9, 0.05), 0.1, 0.17, 0.7, red)
	ball(p + Vector3(0, 1.35, 0), 0.2, coat).scale = Vector3(1.15, 0.75, 0.75)
	for side in [-1, 1]:
		cyl(p + Vector3(side * 0.24, 1.08, 0), 0.065, 0.055, 0.6, coat).rotation.z = side * 0.12
	ball(p + Vector3(0, 1.6, 0), 0.135, coat)
	cyl(p + Vector3(0, 1.5, 0.03), 0.09, 0.17, 0.2, coat)

func reflector(y):
	mirror = PlanarReflector.new()
	var quad = QuadMesh.new()
	quad.size = Vector2(18, 8)
	mirror.mesh = quad
	mirror.position = Vector3(9.3, y, -14.6)
	mirror.rotation.x = -PI / 2.0
	mirror.layers = 0
	mirror.camera_path = ^"."
	mirror.camera_override = get_viewport().get_camera_3d()
	mirror.far = 420.0
	# A plain, cheap picture: the main camera adds glow and color afterwards
	var plain = Environment.new()
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color(0.10, 0.20, 0.26)
	plain.fog_enabled = true
	plain.fog_light_color = Color(0.13, 0.27, 0.34)
	plain.fog_density = 0.0036
	mirror.custom_environment = plain
	mirror.set_surface_override_material(0, floor_look)
	add_child(mirror)

# share = size of the mirror picture compared with the window. 0 turns it off.
func reflections(share):
	if share > 0.0:
		mirror.resolution_scale = share
		mirror.public_enable_mirror()
	else:
		mirror.public_disable_mirror()
	floor_look.set_shader_parameter("mirror", 1.0 if share > 0.0 else 0.0)

func person(p, color):
	var body = Node3D.new()
	add_child(body)
	body.position = p
	var dark = mat(Color(0.05, 0.05, 0.09), 0.0, 0.3, 0.4)
	cyl(Vector3(0, 0.75, 0), 0.2, 0.26, 1.5, dark, body)
	ball(Vector3(0, 1.62, 0), 0.15, dark, body)
	cyl(Vector3(0, 1.25, 0), 0.215, 0.23, 0.08, mat(color, 1.5), body)
	return body

func residents(songs):
	if town:
		town.queue_free()
	town = Node3D.new()
	add_child(town)
	var i = 0
	for s in songs.values().slice(-24):
		var plays = 0
		for n in s.plays.values():
			plays += n
		var place = terrace + Vector3((i % 6) * 2.3 - 5.8, 0, 2.6 - floor(i / 6.0) * 1.7)
		var one = person(place, AMBER)
		one.reparent(town)
		one.scale = Vector3.ONE * (1.0 + min(plays, 10) * 0.04)
		words(s.title.left(24), Vector3(0, 2.1, 0), Color.WHITE, 0.4, one).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		i += 1

func react(bass, kick):
	strips.emission_energy_multiplier = 2.6 + bass * 0.9 + kick * 0.5
