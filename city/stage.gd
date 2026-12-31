# The karaoke stage: the spirit fox that follows your voice, the line of light behind it, the cherry tree on the balcony,
# and a flying boat with the audience. All of it is built when you sing for the first time, and hidden when you do not.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const TREE = Vector3(9.1, Layout.DECK_Y, -14.1)
const BOAT = Vector3(-8.5, 147.6, -25.0)
const GUESTS = 26
var game
var fox
var fox_look
var line_look
var path = PackedVector4Array()
var place = Vector3.ZERO
var speed = 0.0
var run = 0.0
var shine = 0.3
var sparks
var blossom_look
var bloom = 0.0
var petals
var boat = Node3D.new()
var arrived = 0.0        # 0 = the boat is far below, 1 = it is here
var here = false
var guests = []
var groups = {}
var sticks

func build():
	hide()
	fox_look = shade("fox")
	var scene = load("res://art/fox.glb").instantiate()
	fox = add_mesh(scene.find_children("*", "MeshInstance3D", true, false)[0].mesh, Vector3.ZERO, fox_look)
	scene.free()
	fox.scale = Vector3.ONE * 1.25
	fox.extra_cull_margin = 2.0
	lamp(Vector3(0, 0.2, 0.3), Color(0.5, 0.85, 1.0), 1.6, 9.0, fox).light_specular = 0.2
	path.resize(64)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 64:
		for side in 2:
			st.set_uv(Vector2(i / 63.0, side))
			st.add_vertex(Vector3.ZERO)
	line_look = shade("voice")
	var line = add_mesh(st.commit(), Vector3.ZERO, line_look)
	line.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))
	# Fox fire: small blue flames that stay behind for a moment
	sparks = flame(0.085, 60, 1.8, 60.0, 0.4, 0.3, [Color(0.16, 0.34, 0.42), Color(0.08, 0.16, 0.36), Color(0.25, 0.05, 0.2, 0)])
	sparks.process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	sparks.process_material.emission_sphere_radius = 0.55
	sparks.position.z = -1.1
	sparks.visibility_aabb = AABB(Vector3(-8, -5, -8), Vector3(16, 10, 16))
	fox.add_child(sparks)
	tree()
	build_boat()

# ---- The cherry tree: branches grow from branches, blossoms sit on the thin ones

func tree():
	var dice = RandomNumberGenerator.new()
	dice.seed = 8
	var bark = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var flowers = []
	var todo = [[Vector3.ZERO, Vector3(-0.10, 1, 0.05), 1.25, 0.150, 0]]
	while todo:
		var b = todo.pop_back()
		var at = b[0]
		var way = b[1].normalized()
		var thick = b[3]
		for k in 3:
			var next = (way + Vector3(dice.randf_range(-0.28, 0.28), dice.randf_range(-0.10, 0.16), dice.randf_range(-0.28, 0.28))).normalized()
			var to = at + next * b[2] / 3.0
			branch(bark, at, to, thick, thick * 0.84)
			if b[4] >= 2:
				for f in 3 if b[4] == 2 else 5:
					flowers.append(at.lerp(to, dice.randf()) + Vector3(dice.randf_range(-0.10, 0.10), dice.randf_range(-0.07, 0.12), dice.randf_range(-0.10, 0.10)))
			at = to
			way = next
			thick *= 0.84
		if b[4] < 4:
			for k in 3 if b[4] < 3 else 2:
				var a = k * TAU / 3.0 + dice.randf_range(-0.6, 0.6)
				var out = Vector3(cos(a), 0, sin(a))
				todo.append([at, way * 0.55 + out * dice.randf_range(0.65, 0.95) + Vector3(0, 0.12, 0), b[2] * dice.randf_range(0.66, 0.82), thick * 0.72, b[4] + 1])
	bark.generate_normals()
	var node = Node3D.new()
	add_child(node)
	node.position = TREE + Vector3(0, 0.45, 0)
	add_mesh(bark.commit(), Vector3.ZERO, mat(Color(0.075, 0.045, 0.05), 0.0, 0.0, 0.8), node)
	cyl(Vector3(0, -0.2, 0), 0.62, 0.50, 0.55, mat(Color(0.03, 0.05, 0.10), 0.0, 0.6, 0.35), node)
	cyl(Vector3(0, 0.06, 0), 0.64, 0.64, 0.03, neon(PINK), node)
	blossom_look = shade("blossom")
	var quad = QuadMesh.new()
	quad.size = Vector2(0.15, 0.15)
	var places = []
	var custom = []
	for f in flowers:
		places.append(Transform3D(Basis.from_euler(Vector3(dice.randf_range(-1.1, 1.1), dice.randf() * TAU, dice.randf() * TAU)), f))
		# The lowest ones open first
		custom.append(Color(clampf(f.y / 4.2 * 0.6 + dice.randf() * 0.4, 0.0, 0.98), dice.randf(), 0, 0))
	var all = copies(quad, blossom_look, places, custom)
	all.get_parent().remove_child(all)
	node.add_child(all)
	lamp(Vector3(0, 1.0, 1.0), Color(1.0, 0.55, 0.75), 0.9, 6.0, node).light_specular = 0.0
	# Petals in the wind, around you
	var cut = SurfaceTool.new()   # one petal: pointed at the stem, with a small notch at the other end
	cut.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim = [Vector2(-0.042, 0), Vector2(-0.018, 0.021), Vector2(0.014, 0.027), Vector2(0.040, 0.013), Vector2(0.030, 0), Vector2(0.040, -0.013), Vector2(0.014, -0.027), Vector2(-0.018, -0.021)]
	for i in range(1, rim.size() - 1):
		for k in [0, i, i + 1]:
			cut.add_vertex(Vector3(rim[k].x, rim[k].y, absf(rim[k].y) * 0.4))
	var one = cut.commit()
	var look = mat(Color(1.0, 0.62, 0.78))
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	one.surface_set_material(0, look)
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(9, 4, 5)
	pm.particle_flag_rotate_y = false
	pm.direction = Vector3(-1, -0.25, 0.1)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.7
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(-0.15, -0.30, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.1
	pm.turbulence_noise_scale = 2.2
	pm.angle_max = 360.0
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	petals = GPUParticles3D.new()
	petals.amount = 420
	petals.lifetime = 7.0
	petals.process_material = pm
	petals.draw_pass_1 = one
	petals.transform_align = GPUParticles3D.TRANSFORM_ALIGN_DISABLED
	petals.position = Layout.EYE + Vector3(3, 2.0, -9)
	petals.visibility_aabb = AABB(Vector3(-20, -14, -14), Vector3(40, 24, 28))
	add_child(petals)

func branch(st, a, b, ra, rb):
	var y = (b - a).normalized()
	var x = y.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var z = x.cross(y)
	for i in 6:
		var c = [cos(i * TAU / 6.0), sin(i * TAU / 6.0), cos((i + 1) * TAU / 6.0), sin((i + 1) * TAU / 6.0)]
		var q = [a + (x * c[0] + z * c[1]) * ra, a + (x * c[2] + z * c[3]) * ra, b + (x * c[2] + z * c[3]) * rb, b + (x * c[0] + z * c[1]) * rb]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(q[k])

# ---- The audience comes on a flying pleasure boat with paper lanterns

func build_boat():
	add_child(boat)
	var wood = mat(Color(0.055, 0.025, 0.022), 0.0, 0.1, 0.5)
	var red = mat(Color(0.22, 0.02, 0.025), 0.0, 0.2, 0.4)
	box(Vector3(0, -0.35, 0), Vector3(15.0, 0.7, 4.0), wood, boat)
	box(Vector3(0, -0.02, 0), Vector3(15.3, 0.10, 4.3), red, boat)
	for side in [-1, 1]:
		var bow = PrismMesh.new()
		bow.size = Vector3(0.95, 3.0, 4.0)
		add_mesh(bow, Vector3(side * 8.7, -0.16, 0), wood, boat).rotation.z = -side * PI / 2.0
		box(Vector3(side * 5.0, -0.85, 0), Vector3(2.2, 0.3, 2.6), mat(Color(0.05, 0.06, 0.08), 0.0, 0.8, 0.3), boat)
		box(Vector3(side * 5.0, -1.02, 0), Vector3(1.8, 0.06, 2.2), neon(TEAL), boat)
		for x in [-7.2, -2.4, 2.4, 7.2]:
			box(Vector3(x, 1.5, side * 1.95), Vector3(0.09, 3.0, 0.09), red, boat)
		box(Vector3(0, 3.0, side * 1.95), Vector3(15.0, 0.07, 0.07), red, boat)
		box(Vector3(0, 0.85, side * 2.0), Vector3(15.0, 0.06, 0.06), neon(AMBER), boat)
	var paper = mat(Color(1.0, 0.20, 0.10), 1.5)
	var ball_ = SphereMesh.new()
	ball_.radius = 0.24
	ball_.height = 0.60
	ball_.radial_segments = 12
	ball_.rings = 6
	var spots = []
	for i in 13:
		for side in [-1, 1]:
			spots.append(Transform3D(Basis(), Vector3(-7.2 + i * 1.2, 2.62, side * 1.95)))
	var row = copies(ball_, paper, spots)
	row.get_parent().remove_child(row)
	boat.add_child(row)
	var name_ = words("歌声丸", Vector3(0, -0.40, 2.03), Color(1.0, 0.85, 0.5), 0.62, boat)
	name_.no_depth_test = false
	for x in [-4.5, 0.0, 4.5]:
		lamp(Vector3(x, 2.4, 1.0), Color(1.0, 0.45, 0.22), 1.5, 5.5, boat).light_specular = 0.1
	# People: mixed from the same parts as everybody else in the city
	var people = game.city.people
	var dice = RandomNumberGenerator.new()
	dice.seed = 4
	for i in GUESTS:
		var kind = people.WOMEN if i % 2 else people.MEN
		guests.append({"head": kind[dice.randi() % 4], "body": kind[dice.randi() % 4], "row": i, "at": Vector3(-6.8 + (i % 13) * 1.13 + dice.randf_range(-0.2, 0.2), 0.03, 1.25 if i < 13 else 0.15), "turn": dice.randf_range(-0.3, 0.3) + 0.25, "late": dice.randf()})
	for p in 2:
		for i in 8:
			var those = guests.filter(func(g): return [g.head, g.body][p] == i)
			if those:
				var g = people.many(people.parts[p][i][1], those.size(), people.plain_looks[p][i])
				g.custom_aabb = AABB(Vector3(-10, -1, -4), Vector3(20, 6, 8))
				boat.add_child(g)
				groups[[p, i]] = [g.multimesh, those]
	var stick = CapsuleMesh.new()
	stick.radius = 0.035
	stick.height = 0.46
	stick.radial_segments = 6
	stick.rings = 1
	stick.material = mat(Color.WHITE, 0.0)
	stick.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stick.material.vertex_color_use_as_albedo = true
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = stick
	mm.instance_count = GUESTS
	for i in GUESTS:
		mm.set_instance_color(i, [Color(0.05, 1.3, 1.6), Color(1.7, 0.12, 0.8), Color(0.15, 1.5, 0.3), Color(1.7, 0.75, 0.05)][i % 4])
	sticks = mm
	var n = MultiMeshInstance3D.new()
	n.multimesh = mm
	n.custom_aabb = AABB(Vector3(-10, -1, -4), Vector3(20, 6, 8))
	boat.add_child(n)

# ---- Coming and going

func enter():
	here = true
	show()
	bloom = 0.0
	place = Layout.EYE + Vector3(-9.0, -3.0, -7.0)
	for i in 64:
		path[i] = Vector4(place.x - i * 0.1, place.y, place.z, 0.0)

func leave():
	here = false

func react(t, delta, k):
	if not visible:
		return
	arrived = move_toward(arrived, 1.0 if here else 0.0, delta / 5.0)
	if arrived <= 0.0 and not here:
		hide()
		return
	var cheer = clampf(k.cheering, 0.0, 1.0)
	var c = game.cam.global_transform
	# The fox flies in front of you. High notes lift it, long notes make it shine
	var singing = k.note > 0.0
	var want = c * Vector3(0.7 + sin(t * 0.31) * 1.1, lerpf(-0.75, 2.05, k.height) + sin(t * 1.9) * 0.05, -6.6 + sin(t * 0.23) * 0.5)
	if not here:
		want = c * Vector3(14.0, 5.0, -10.0)
	if cheer > 0.0:   # a lap of honour
		want = c * Vector3(sin(t * 1.7) * 2.6, 1.0 + cos(t * 1.7) * 0.9, -6.6 + cos(t * 1.7) * 0.8)
	var before = place
	place = place.lerp(want, 1.0 - exp(-delta * (7.0 if here else 1.2)))
	speed = lerpf(speed, (place.y - before.y) / maxf(delta, 0.001), 1.0 - exp(-delta * 6.0))
	run += delta * (4.6 + absf(speed) * 0.8 + cheer * 2.0)
	shine = lerpf(shine, clampf(0.75 + k.held * 0.4, 0.0, 1.3) if singing or cheer > 0.0 else 0.28, 1.0 - exp(-delta * 5.0))
	fox_look.set_shader_parameter("run", run)
	fox_look.set_shader_parameter("glow", shine)
	fox_look.set_shader_parameter("tilt", clampf(speed * 0.35, -0.9, 0.9))
	fox.global_position = place
	fox.global_basis = (c.basis * Basis(Vector3.UP, PI / 2.0 - 0.32) * Basis(Vector3.RIGHT, clampf(-speed * 0.12, -0.5, 0.5))).scaled(Vector3.ONE * 1.25)
	sparks.emitting = singing or cheer > 0.0
	# The line drifts away to the left, and keeps the shape of the melody
	var drift = -c.basis.x * delta * 2.4
	var root = place + fox.global_basis * Vector3(0, 0.12, -0.9)   # it leaves from the tails
	path[0] = Vector4(root.x, root.y, root.z, lerpf(path[0].w, clampf(shine, 0.0, 1.0) if singing or cheer > 0.0 else 0.0, 1.0 - exp(-delta * 12.0)))
	for i in range(1, 64):
		path[i] += Vector4(drift.x, drift.y, drift.z, 0.0)
	var from = Vector3(path[1].x, path[1].y, path[1].z)
	if from.distance_to(root) > 0.13:
		for i in range(63, 1, -1):
			path[i] = path[i - 1]
		path[1] = path[0]
	line_look.set_shader_parameter("path", path)
	# Long notes open the blossoms
	if k.held > 0.7:
		bloom = minf(1.0, bloom + delta * 0.10)
	if cheer > 0.0:
		bloom = minf(1.0, bloom + delta * 0.25)
	blossom_look.set_shader_parameter("bloom", bloom)
	petals.amount_ratio = clampf(bloom * 0.55 + (0.35 if k.held > 0.7 else 0.0) + cheer * 0.4, 0.0, 1.0)
	petals.emitting = petals.amount_ratio > 0.02
	audience(t, delta, cheer)

func audience(t, _delta, cheer):
	var ear = game.ear
	var ease_ = smoothstep(0.0, 1.0, arrived)
	boat.position = BOAT + Vector3(-10.0 * (1.0 - ease_), -26.0 * (1.0 - ease_) + sin(t * 0.6) * 0.16, 0)
	boat.rotation = Vector3(sin(t * 0.5) * 0.012, 0.30, sin(t * 0.43) * 0.014)
	var dance = clampf(0.25 + ear.energy * ear.awake * 0.6 + cheer, 0.0, 1.0)
	for g in guests:
		g.up = absf(sin(t * 5.2 + g.late * 5.0)) * 0.34 * cheer
	for key in groups:
		var p = key[0]
		var mm = groups[key][0]
		for i in groups[key][1].size():
			var g = groups[key][1][i]
			var size = game.city.people.TALL[g.body] / game.city.people.TALL[g.head] if p == 0 else 1.0
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, g.turn).scaled(Vector3.ONE * size), g.at + Vector3(0, g.up, 0)))
			mm.set_instance_custom_data(i, Color(0.0, 0.0, dance, g.row + 0.3))
	# Glow sticks swing with the beat, all together
	for i in GUESTS:
		var g = guests[i]
		var a = sin(ear.clock * PI + g.late * 0.5) * (0.35 + 0.35 * dance)
		var hand = g.at + Vector3(0.24, 1.62 + g.up + cheer * 0.22, 0.12)
		sticks.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, a), hand + Vector3(-sin(a) * 0.32, cos(a) * 0.32, 0)))
