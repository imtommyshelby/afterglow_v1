# Everybody in the city: passers-by, the residents your songs bring, and your own body.
# Eight characters are sculpted by tools/people.py; shaders/people.gdshaderinc makes them walk, stand and dance.
extends "res://city/part.gd"

const Plan = preload("res://city/plan.gd")
const NAMES = ["REI", "AYA", "KAITO", "SEN", "MIO", "GORO", "YUKI", "JUN"]
const STRIDE = 2.15
const CROWD = 64
var meshes = []
var looks = []
var walkers = []
var far_meshes = []
var drawn = []          # two groups of copies per character: close by, and far away in less detail
var residents = []
var groove = 0.0
var energy = 0.0
var town = Node3D.new()
var light               # the light map, so people made later are lit too

func build():
	var scene = load("res://art/people/people.glb").instantiate()
	for n in NAMES:
		meshes.append(scene.find_child(n.to_lower(), true, false).mesh)
		far_meshes.append(scene.find_child(n.to_lower() + "_light", true, false).mesh)
	scene.free()
	for i in 8:
		looks.append(look([Color(1.0, 0.25, 0.62), Color(0.55, 0.3, 1.0)][i % 2], [Color(0.2, 0.85, 1.0), Color(1.0, 0.75, 0.25)][int(i / 3.0) % 2]))
		for mesh in [meshes[i], far_meshes[i]]:
			var group = many(mesh, CROWD / 8, looks[i])
			group.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 900, 2e5))
			group.layers = 1 << 18  # not drawn in the wet floor mirror
			add_child(group)
			drawn.append(group.multimesh)
	for i in CROWD:
		walkers.append({"block": null, "along": randf() * 1000.0, "way": [1.0, -1.0].pick_random(), "speed": randf_range(1.05, 1.7) if randf() < 0.75 else 0.0, "in": randf_range(1.3, 2.7), "step": randf() * 6.0, "turn": 0.0})
	add_child(town)

func look(left, right):
	var m = shade("person", {"faces": load("res://art/people/faces.png"), "left_light": left, "right_light": right})
	m.next_pass = shade("person_line")
	if light:
		light.join(m)
	return m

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

# One person on their own, for you and for the residents
func single(who):
	var node = many(meshes[who], 1, look(PINK, TEAL))
	node.multimesh.set_instance_transform(0, Transform3D())
	node.multimesh.set_instance_custom_data(0, Color(0, 0, 0, who))
	node.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3, 3))
	return node

# Where you are after walking "along" metres around a block's pavement: [place, direction]
func pavement(b, along, inset):
	var q = Plan.rect(b).grow(-inset)
	var s = fposmod(along, (q.size.x + q.size.y) * 2.0)
	for side in [[q.position, Vector2(1, 0), q.size.x], [Vector2(q.end.x, q.position.y), Vector2(0, 1), q.size.y], [q.end, Vector2(-1, 0), q.size.x], [Vector2(q.position.x, q.end.y), Vector2(0, -1), q.size.y]]:
		if s <= side[2]:
			return [side[0] + side[1] * s, side[1]]
		s -= side[2]
	return [q.position, Vector2(1, 0)]

# Each remembered song is one resident, waiting in front of the balcony tower. New ones arrive in a line of light.
func settle(songs):
	var known = {}
	for r in residents:
		known[r.key] = r
	var list = []
	for key in songs:
		var plays = 0
		for month in songs[key].plays:
			plays += int(songs[key].plays[month])
		list.append([plays, key])
	list.sort_custom(func(a, b): return a[0] > b[0])
	list = list.slice(0, 14)
	for i in list.size():
		var song = songs[list[i][1]]
		var plays = list[i][0]
		var r = known.get(list[i][1])
		if not r:
			var who = absi(String(list[i][1]).hash()) % 8
			r = {"key": list[i][1], "who": who, "seen": 0.0 if not residents.is_empty() or list.size() == 1 else 1.0, "node": Node3D.new(), "body": single(who)}
			r.node.add_child(r.body)
			town.add_child(r.node)
			var tag = words("", Vector3(0, 2.12, 0), TEAL, 0.13, r.node)
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.outline_size = 12
			tag.outline_modulate = Color(0, 0, 0, 0.6)
			tag.visibility_range_end = 22.0
			r.tag = tag
			residents.append(r)
			var spot = residents.size() - 1
			r.node.position = Vector3(-6.0 + spot * 2.1, 0.12, -15.0 - (spot % 2) * 1.3)
			r.node.rotation.y = PI + sin(spot * 2.4) * 0.7
		r.tag.text = "%s\n♪ %s" % [NAMES[r.who], song.title]
		r.tag.modulate = AMBER.lightened(0.3) if plays >= 10 else TEAL.lightened(0.3)
		r.line = "%s: \"%s\" brought me here. You have played it %d time%s." % [NAMES[r.who], song.title, plays, "" if plays == 1 else "s"]

func react(t, delta, bass, kick, you):
	energy = lerpf(energy, bass, 1.0 - exp(-delta * 1.5))
	groove += delta * (0.9 + energy * 1.3)
	for l in looks:
		pulse(l, kick)
	var here = Plan.block_at(you)
	var count = []
	count.resize(16)
	count.fill(0)
	for i in CROWD:
		var w = walkers[i]
		if w.block == null or absi(w.block.x - here.x) > 1 or absi(w.block.y - here.y) > 1:
			w.block = here + Vector2i([-1, 0, 0, 0, 1].pick_random(), [-1, 0, 0, 0, 1].pick_random())
		var spot = pavement(w.block, w.along, w.in)
		# People step around you
		var near = Vector2(you.x, you.z).distance_to(spot[0])
		var go = w.speed
		if near < 1.1 and you.y < 3.0:
			go = 0.0
		w.along += go * w.way * delta
		w.step += go * STRIDE * delta
		var face = spot[1] * w.way if w.speed > 0.0 else Vector2(spot[1].y, -spot[1].x)
		w.turn = lerp_angle(w.turn, atan2(face.x, face.y), 1.0 - exp(-delta * 6.0))
		var who = (i % 8) * 2 + (0 if near < 11.0 and you.y < 60.0 else 1)
		drawn[who].set_instance_transform(count[who], Transform3D(Basis(Vector3.UP, w.turn), Vector3(spot[0].x, 0.12, spot[0].y)))
		drawn[who].set_instance_custom_data(count[who], Color(w.step, clampf(go * 0.27, 0.0, 1.0), clampf(energy * 1.6 - 0.35, 0.0, 1.0) if w.speed == 0.0 else 0.0, i))
		count[who] += 1
	for k in 16:
		drawn[k].visible_instance_count = count[k]
	town.visible = you.distance_to(Vector3(8, 0, -15)) < 130.0
	for r in residents:
		r.seen = min(r.seen + delta * 0.4, 1.0)
		var m = r.body.material_override
		pulse(m, kick)
		m.set_shader_parameter("seen", r.seen)
		m.next_pass.set_shader_parameter("seen", r.seen)
		r.body.multimesh.set_instance_custom_data(0, Color(0, 0, clampf(energy * 1.6 - 0.25, 0.0, 1.0), r.who + 0.3))

func pulse(material, kick):
	for m in [material, material.next_pass]:
		m.set_shader_parameter("groove", groove)
	material.set_shader_parameter("beat", kick)
