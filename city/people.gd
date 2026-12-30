# Everybody's body: the passers-by, you, and the residents (city/residents.gd decides who those are).
# Eight characters are sculpted by tools/people.py. Any head fits any body of the same build, and every color can be
# swapped, so people are mixed from parts. shaders/people.gdshaderinc makes them walk, stand and dance.
extends "res://city/part.gd"

const Plan = preload("res://city/plan.gd")
const NAMES = ["REI", "AYA", "KAITO", "SEN", "MIO", "GORO", "YUKI", "JUN"]
const WOMEN = [0, 1, 4, 6]
const MEN = [2, 3, 5, 7]
const HAIR = [["dfe9ff", "8fa0dd"], ["ff8fb4", "ff8fb4"], ["ff7a2a", "ffd21f"], ["9fdcff", "ffffff"], ["2a2f55", "7a4aff"], ["e9e2c8", "ffb0c8"], ["8ff0e8", "3a7bff"], ["1c1c26", "1c1c26"], ["1c1c26", "ff2a5f"], ["8a2438", "ff5a4a"],
	["5b3a2a", "a8683a"], ["f4d27a", "fff2c0"], ["b99cff", "ff9ae0"], ["2f7a58", "9dffb0"], ["f7f7fb", "ff4f8a"], ["24304a", "3ad8ff"], ["c65a2a", "ffb46a"], ["6a6f80", "d5dbe8"]]
const COAT = [["f3f4fb", "8b90b8"], ["23263a", "0f101c"], ["f2c81a", "8d5a10"], ["1c2a3c", "0b111c"], ["d83a4a", "6e1230"], ["e6dfd2", "8f8578"], ["7a3aff", "2f1478"], ["2a4a3a", "10201a"], ["ff7a3a", "5a1f10"], ["2f6bd8", "101f52"],
	["ff9ac2", "7a2a56"], ["6b4a34", "2a1a12"], ["3fb8a8", "0f4a48"], ["15151c", "8a1230"], ["b8c24a", "3a4014"], ["5a5f70", "22242e"]]
const TRIM = ["ff2a4f", "2f9bff", "d8ff2a", "ffd24a", "4affea", "ffb02a", "ff4ae0", "7dff6a", "ff6a2a", "b08aff"]
const TROUSERS = ["2b2d40", "1a1b22", "4a4e5e", "3a2c28", "1c2c48", "5c5648"]
const SKIN = ["ffe9e2", "f6d0b8", "e6b592", "c98f6a", "9a6545", "704832"]
const FAST = 7.0         # metres a second that count as running flat out
const CROWD = 64
const YOU = 64           # wardrobe rows: 0 to 63 passers-by, 64 to 71 you, 72 to 127 residents
const BASE = 1.79        # height of the clay model, see tools/people.py
const TALL = [1.70, 1.74, 1.83, 1.86, 1.71, 1.88, 1.72, 1.81]
var parts = []           # parts[head or body][which character][near or far] = mesh
var part_looks = [[], []]
var plain_looks = [[], []]   # the same without the outline
var looks = []
var walkers = []
var drawn = [[], []]     # the crowd's copies, in the same order as parts
var springs = {}         # row: how hair and coat hang and move right now
var hurry = 0.0          # above 0 while the dragon breathes fire: people run
var rows = Image.create(10, 128, false, Image.FORMAT_RGBAF)
var wardrobe
var changed = false
var groove = 0.0
var energy = 0.0

func build():
	wardrobe = ImageTexture.create_from_image(rows)
	var made = JSON.parse_string(FileAccess.get_file_as_string("res://art/people/cast.json"))
	var scene = load("res://art/people/people.glb").instantiate()
	for p in 2:
		parts.append([])
		for i in 8:
			var n = NAMES[i].to_lower() + ["_head", "_body"][p]
			parts[p].append([scene.find_child(n, true, false).mesh, scene.find_child(n + "_light", true, false).mesh])
			var m = shade("person", {"faces": load("res://art/people/faces.png"), "wardrobe": wardrobe})
			for key in ["hair", "coat", "coat2", "dark", "trim", "skin"]:
				m.set_shader_parameter("was_" + key, Vector3(made[i][key][0], made[i][key][1], made[i][key][2]))
			var plain = m.duplicate()   # far people have no ink outline: nobody can see it, and it costs 2 ms
			m.next_pass = shade("person_line", {"wardrobe": wardrobe})
			part_looks[p].append(m)
			plain_looks[p].append(plain)
			for l in [m, m.next_pass, plain]:
				l.set_shader_parameter("size", TALL[i] / BASE)
			looks.append(m)
			looks.append(plain)
			drawn[p].append([])
			for far in 2:
				var group = many(parts[p][i][far], CROWD, plain if far else m)
				group.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 900, 2e5))
				group.layers = 1 << 18  # not drawn in the wet floor mirror
				if far == 0:
					casts(group)
				add_child(group)
				drawn[p][i].append(group.multimesh)
	scene.free()
	var dice = RandomNumberGenerator.new()
	dice.seed = 11
	for i in CROWD:
		var kind = WOMEN if i % 2 else MEN
		dress(i, outfit(dice))
		walkers.append({"head": kind[int(i / 2.0) % 4], "body": kind[int(i / 8.0) % 4], "size": dice.randf_range(0.95, 1.05),
			"block": null, "along": randf() * 1000.0, "way": [1.0, -1.0].pick_random(), "speed": pace(), "now": 0.0, "in": randf_range(1.3, 2.7), "step": randf() * 6.0, "turn": 0.0})

# Most people walk, some stand around, and a few are out for a run
func pace():
	var luck = randf()
	return 0.0 if luck < 0.24 else (randf_range(3.2, 4.0) if luck > 0.90 else randf_range(1.05, 1.7))

# How far the legs move through a step for every metre, so that feet stay where they were put down.
# Steps get longer with speed. The numbers must match step_length() in shaders/people.gdshaderinc
static func stride(speed, tall = 1.76):
	return PI / ((0.42 + 1.55 * clampf(speed / FAST, 0.0, 1.0)) * tall / BASE)

# Hair and coats hang on springs: they stay behind when you start, fly on when you stop, stream back when you run,
# swing out when you turn and float up when you fall
func swing(row, speed, turn, step, delta):
	delta = clampf(delta, 0.001, 0.035)
	if not springs.has(row):
		springs[row] = {"hair": Vector3.ZERO, "hair_speed": Vector3.ZERO, "coat": Vector3.ZERO, "coat_speed": Vector3.ZERO, "speed": speed, "turn": turn}
	var s = springs[row]
	var back = Basis(Vector3.UP, -turn)
	var v = back * speed
	var push = back * (speed - s.speed) / delta
	var spin = clampf(angle_difference(s.turn, turn) / delta, -9.0, 9.0)
	var go = clampf(Vector2(v.x, v.z).length() / FAST, 0.0, 1.0)
	s.speed = speed
	s.turn = turn
	var force = -push.limit_length(28.0) * 0.5 - v * Vector3(1.6, 2.0, 2.6) + Vector3(spin * 1.1 + sin(step) * go * 4.0, cos(step * 2.0) * go * 12.0, 0.0)
	s.hair_speed += (force - s.hair * 62.0 - s.hair_speed * 5.0) * delta
	s.hair += s.hair_speed * delta
	s.hair = Vector3(clampf(s.hair.x, -0.22, 0.22), clampf(s.hair.y, -0.03, 0.30), clampf(s.hair.z, -0.42, 0.07))
	s.coat_speed += (force * 0.85 - s.coat * 44.0 - s.coat_speed * 5.5) * delta
	s.coat += s.coat_speed * delta
	s.coat = Vector3(clampf(s.coat.x, -0.14, 0.14), clampf(s.coat.y, -0.02, 0.24), clampf(s.coat.z, -0.34, 0.10))
	# What swings out also rises, because it does not get longer
	rows.set_pixel(8, row, Color(s.hair.x, s.hair.y + (s.hair.x * s.hair.x + s.hair.z * s.hair.z) * 1.3, s.hair.z, 1.0))
	rows.set_pixel(9, row, Color(s.coat.x, s.coat.y + (s.coat.x * s.coat.x + s.coat.z * s.coat.z) * 1.1, s.coat.z, 1.0))
	changed = true

# A random set of colors. The numbers point into the lists above, so they are easy to save
func outfit(dice):
	return {"hair": dice.randi() % HAIR.size(), "coat": dice.randi() % COAT.size(), "trim": dice.randi() % TRIM.size(), "trousers": dice.randi() % TROUSERS.size(), "skin": dice.randi() % SKIN.size()}

func dress(row, o, gold = false):
	var c = [HAIR[o.hair][0], HAIR[o.hair][1], COAT[o.coat][0], COAT[o.coat][1], TROUSERS[o.trousers], "ffc83a" if gold else TRIM[o.trim], SKIN[o.skin]]
	for i in 7:
		var paint = Color(c[i]).srgb_to_linear()
		paint.a = 1.0
		rows.set_pixel(i, row, paint)
	changed = true

# How far somebody has arrived (0 to 1) and how faded they are (0 to 1)
func presence(row, seen, fade):
	var state = Color(seen, fade, 0, 1)
	if rows.get_pixel(7, row) != state:
		rows.set_pixel(7, row, state)
		changed = true

func many(mesh, count, material):
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func casts(node):
	node.layers |= SHADOWS
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# One person on their own, for you and for the residents
func single(row, head, body):
	var node = Node3D.new()
	for p in 2:
		var i = [head, body][p]
		var one = many(parts[p][i][0], 1, part_looks[p][i])
		one.multimesh.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * (TALL[body] / TALL[head] if p == 0 else 1.0)), Vector3.ZERO))
		one.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3, 3))
		casts(one)
		node.add_child(one)
	node.set_meta("who", [head, body])
	pose(node, row, 0.0, 0.0, 0.0)
	return node

func pose(node, row, step, go, dance):
	for p in 2:
		node.get_child(p).multimesh.set_instance_custom_data(0, Color(step, go, dance, row + 0.3))

# Swaps between the detailed model, and a light one that the wet floor mirror leaves out
func detail(node, near):
	if node.get_meta("near", true) != near:
		node.set_meta("near", near)
		for p in 2:
			var i = node.get_meta("who")[p]
			node.get_child(p).multimesh.mesh = parts[p][i][0 if near else 1]
			node.get_child(p).material_override = (part_looks if near else plain_looks)[p][i]
			node.get_child(p).layers = 1 | SHADOWS if near else 1 << 18

# Where you are after walking "along" metres around a block's pavement: [place, direction]
func pavement(b, along, inset):
	var q = Plan.rect(b).grow(-inset)
	var s = fposmod(along, (q.size.x + q.size.y) * 2.0)
	for side in [[q.position, Vector2(1, 0), q.size.x], [Vector2(q.end.x, q.position.y), Vector2(0, 1), q.size.y], [q.end, Vector2(-1, 0), q.size.x], [Vector2(q.position.x, q.end.y), Vector2(0, -1), q.size.y]]:
		if s <= side[2]:
			return [side[0] + side[1] * s, side[1]]
		s -= side[2]
	return [q.position, Vector2(1, 0)]

func react(t, delta, ear, you, ground, burning = false):
	hurry = 5.0 if burning else maxf(hurry - delta, 0.0)
	energy = ear.energy * ear.awake
	groove = ear.clock   # so everybody dances on the beat
	for l in looks:
		l.set_shader_parameter("groove", groove)
		l.set_shader_parameter("beat", ear.kick)
		if l.next_pass:
			l.next_pass.set_shader_parameter("groove", groove)
	var here = Plan.block_at(you)
	var count = []
	count.resize(32)
	count.fill(0)
	for i in CROWD:
		var w = walkers[i]
		if w.block == null or absi(w.block.x - here.x) > 1 or absi(w.block.y - here.y) > 1:
			w.block = here + Vector2i([-1, 0, 0, 0, 1].pick_random(), [-1, 0, 0, 0, 1].pick_random())
		var spot = pavement(w.block, w.along, w.in)
		# People step around you
		var near = Vector2(you.x, you.z).distance_to(spot[0])
		var go = w.speed * lerpf(1.0, 0.78 + energy * 0.45, ear.awake)
		if hurry > 0.0 and go > 0.0:
			go = 3.6 + fmod(i * 0.37, 1.6)   # everybody who was walking runs for cover
		if near < 1.1 and you.y < 3.0:
			go = 0.0
		w.now = lerpf(w.now, go, 1.0 - exp(-delta * (9.0 if go < 0.1 else 3.5)))
		go = w.now
		w.along += go * w.way * delta
		w.step = fposmod(w.step + go * stride(go, TALL[w.body]) * delta, TAU)
		var face = spot[1] * w.way if w.speed > 0.0 else Vector2(spot[1].y, -spot[1].x)
		w.turn = lerp_angle(w.turn, atan2(face.x, face.y), 1.0 - exp(-delta * 6.0))
		var far = 0 if near < 7.5 and you.y < 60.0 else 1
		var how = Color(w.step, clampf(go / FAST, 0.0, 1.0), clampf(energy * 1.6 - 0.35, 0.0, 1.0) if w.speed == 0.0 else 0.0, i + 0.3)
		if near < 45.0 and you.y < 60.0:
			ground.spot(Vector3(spot[0].x, 0.12, spot[0].y), Vector2(1.15, 1.0), 0.0, 0.85)
		if near < 14.0 and you.y < 60.0:
			swing(i, Vector3(sin(w.turn), 0, cos(w.turn)) * go, w.turn, w.step, delta)
		for p in 2:
			var kind = [w.head, w.body][p]
			var size = w.size * (TALL[w.body] / TALL[w.head] if p == 0 else 1.0)
			var group = drawn[p][kind][far]
			var slot = p * 16 + kind * 2 + far
			group.set_instance_transform(count[slot], Transform3D(Basis(Vector3.UP, w.turn).scaled(Vector3.ONE * size), Vector3(spot[0].x, 0.12, spot[0].y)))
			group.set_instance_custom_data(count[slot], how)
			count[slot] += 1
	for p in 2:
		for i in 8:
			for far in 2:
				drawn[p][i][far].visible_instance_count = count[p * 16 + i * 2 + far]

# After everybody has moved
func finish():
	if changed:
		wardrobe.update(rows)
		changed = false
