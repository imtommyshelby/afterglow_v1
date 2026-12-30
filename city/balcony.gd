# The balcony you start on: wet floor, railing, light strips and the lift. It also owns the one mirror
# that makes wet ground shine: the mirror lies on the balcony while you are up there, and on the street below otherwise.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const CORNERS = [Vector2(4.1, -17.7), Vector2(17.5, -14.6), Vector2(15.2, -11.6), Vector2(1.2, -14.4)]
const GLOW = Color(0.8, 1.0, 0.95)
var mirror
var working = false
var floor_look
var strips
var street_look
var doors = []          # the balcony lift, then the street lift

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
	for x in [3.5, 8.0, 13.0]:
		lamp(Vector3(x, y + 1.6, -15.2), GLOW, 0.6, 6.0).light_specular = 0.0
	lift(Vector3(11.0, y, -12.3), 0.0)
	lift(Vector3(1.5, 0.12, -13.1), 0.0)
	var body = StaticBody3D.new()
	add_child(body)
	solid(body, Vector3(9.0, y - 0.56, -14.6), Vector3(18, 1.1, 8))
	for i in [0, 2, 3]:
		var from = at(i, y)
		var to = at((i + 1) % 4, y)
		var wall = solid(body, (from + to) / 2.0 + Vector3(0, 0.6, 0), Vector3(0.1, 1.2, from.distance_to(to)))
		wall.look_at_from_position(wall.position, to + Vector3(0, 0.6, 0))
	reflector(y)

func solid(body, where, size):
	var c = CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	body.add_child(c)
	c.position = where
	return c

# A lift door with a lit frame. Press E in front of it.
func lift(p, turn):
	var node = Node3D.new()
	add_child(node)
	node.position = p
	node.rotation.y = turn
	add_mesh(QuadMesh.new(), Vector3(0, 1.15, -0.003), mat(Color(1.0, 0.86, 0.66), 1.1), node).basis = Basis(Vector3.UP, PI).scaled(Vector3(1.9, 2.25, 1))
	var pair = []
	var steel = mat(Color(0.10, 0.11, 0.13), 0.0, 0.8, 0.35)
	box(Vector3(0, 1.4, 0.35), Vector3(2.6, 2.8, 0.7), mat(Color(0.03, 0.033, 0.04), 0.0, 0.5, 0.4), node)
	for side in [-1, 1]:
		pair.append(box(Vector3(side * 0.5, 1.15, -0.04), Vector3(0.98, 2.25, 0.06), steel, node))
		box(Vector3(side * 1.08, 1.2, -0.05), Vector3(0.06, 2.4, 0.06), mat(TEAL, 2.5), node)
	box(Vector3(0, 2.42, -0.05), Vector3(2.2, 0.06, 0.06), mat(TEAL, 2.5), node)
	words("昇降機", Vector3(0, 2.62, -0.06), AMBER, 0.24, node).rotation.y = PI
	doors.append(pair)

# Somebody arrives: the doors slide apart, wait, and close
func open(which):
	for k in 2:
		var door = doors[which][k]
		var side = [-1, 1][k]
		var move = create_tween()
		move.tween_property(door, "position:x", side * 0.98, 0.6).set_trans(Tween.TRANS_SINE)
		move.parallel().tween_property(door, "scale:x", 0.12, 0.6)
		move.tween_interval(2.4)
		move.tween_property(door, "position:x", side * 0.5, 0.7)
		move.parallel().tween_property(door, "scale:x", 1.0, 0.7)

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
	mirror.far = 300.0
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
	working = share > 0.0

func react(ear):
	strips.emission_energy_multiplier = lerpf(2.6, 0.6 + ear.energy * 1.2 + ear.bass * 1.1 + ear.kick * 0.7, ear.awake)

# Moves the mirror to the ground you are standing on
func follow(p):
	var up = p.y > 100.0
	mirror.position = Vector3(9.3, Layout.DECK_Y, -14.6) if up else Vector3(p.x, 0.0, p.z)
	mirror.mesh.size = Vector2(18, 8) if up else Vector2(400, 400)
	mirror.far = 240.0 if up else 150.0
	floor_look.set_shader_parameter("mirror", 1.0 if working and up else 0.0)
	street_look.set_shader_parameter("mirror", 1.0 if working and p.y < 40.0 else 0.0)
	if working and mirror.reflect_viewport:
		var picture = mirror.reflect_viewport.get_texture()
		floor_look.set_shader_parameter("reflection_texture", picture)
		street_look.set_shader_parameter("reflection_texture", picture)
