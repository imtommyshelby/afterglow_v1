# Builds the endless city around you and removes what you leave behind.
# "sectors" are 4 x 4 blocks of skyline, drawn far away. "streets" are single blocks with all the close-up detail.
extends "res://city/part.gd"

const Plan = preload("res://city/plan.gd")
const Layout = preload("res://city/layout.gd")
const SECTOR_REACH = 4
const FACES = ["rei", "aya", "kaito", "sen", "mio", "goro", "yuki", "jun"]
var plan = Plan.new()
var sectors = {}
var streets = {}
var waiting = {}
var again = {}          # places that changed while they were being worked out
var done = []
var lock = Mutex.new()
var walls
var sign_look
var shop_look
var screen_look
var street_look
var pictures
var posters = 0
var map = preload("res://city/light_map.gd").new()
var ground
var box_mesh = BoxMesh.new()
var quad = QuadMesh.new()
var flat = PlaneMesh.new()
var shade_look
var glass
var last_bake = Vector3(1e9, 0, 0)
var high_view = false
var settled = false

func build():
	flat.size = Vector2(1, 1)
	shade_look = shade("shade")
	for c in JSON.parse_string(FileAccess.get_file_as_string("res://art/signs/signs.json")):
		plan.colors.append(Color(c[0], c[1], c[2]))
	walls = shade("facade", {"noise_map": noise(), "concrete_map": surface("concrete"), "lights_map": stack(["lights_office", "lights_homes"])})
	for m in ["color", "normal", "orm"]:
		walls.set_shader_parameter(m + "_map", stack(["office_" + m, "homes_" + m, "works_" + m, "louvre_" + m]))
	sign_look = shade("sign", {"signs": load("res://art/signs/signs.png")})
	shop_look = shade("shop", {"shops": load("res://art/shops.png"), "noise_map": noise()})
	street_look = shade("street", {"noise_map": noise(), "offset": Plan.OFF, "asphalt_map": surface("asphalt"), "concrete_map": surface("concrete")})
	var images = []
	for i in FACES.size():
		var image = load("res://art/screens/%s.png" % FACES[i]).get_image()
		var mine = "user://poster%d.png" % i
		if FileAccess.file_exists(mine):
			image = fit(Image.load_from_file(mine))
		images.append(ready_picture(image))
	pictures = Texture2DArray.new()
	pictures.create_from_images(images)
	screen_look = shade("screen", {"art": pictures})
	ground = MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(3000, 3000)
	ground.material_override = street_look
	add_child(ground)
	var floor_body = StaticBody3D.new()
	var flat = CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(flat)
	add_child(floor_body)
	add_child(map)
	map.start([walls, part_look(), sign_look, shop_look, street_look])
	for spot in Plan.ROUND:
		round_tower(spot)

# Several pictures of the same size, stacked so one material can use them all
func stack(names):
	var images = []
	for n in names:
		images.append(load("res://art/facades/%s.png" % n).get_image())
	var t = Texture2DArray.new()
	t.create_from_images(images)
	return t

func ready_picture(image):
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	return image

# Cuts any picture to the shape of the screens
func fit(image):
	var want = min(image.get_width(), image.get_height() * 0.75)
	var size = Vector2i(int(want), int(want / 0.75))
	var cut = image.get_region(Rect2i((Vector2i(image.get_width(), image.get_height()) - size) / 2, size))
	cut.resize(768, 1024, Image.INTERPOLATE_LANCZOS)
	return cut

func poster(image):
	var i = posters % FACES.size()
	image.save_png("user://poster%d.png" % i)
	pictures.update_layer(ready_picture(fit(image)), i)
	posters += 1

func round_tower(b):
	var q = Plan.rect(b).get_center()
	var high = 178.0
	copies(model("round_top"), part_look(), [Transform3D(Basis(), Vector3(q.x, high - 82.0, q.y))])
	var body = CylinderMesh.new()
	body.top_radius = 9.6
	body.bottom_radius = 9.6
	body.height = high - 81.0
	body.radial_segments = 72
	body.rings = 1
	if not glass:
		glass = walls.duplicate()
		glass.set_shader_parameter("curve", 9.6)
		glass.set_shader_parameter("solo", Vector4(0.31, 0.2, 2.2, 0.5))
		map.looks.append(glass)
	add_mesh(body, Vector3(q.x, body.height / 2.0, q.y), glass)
	for turn in 4:
		var way = Basis(Vector3.UP, turn * PI / 2.0)
		words("テ\nラ\nタ\nワ\n｜", Vector3(q.x, high - 118.0, q.y) + way * Vector3(0, 0, 10.6), TEAL, 7.0).basis = way

func many(mesh, look, numbers, bias = 1.0):
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = numbers.size() / 20
	mm.buffer = numbers
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = look
	node.lod_bias = bias
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func make_sector(s, numbers):
	var node = Node3D.new()
	add_child(node)
	for key in numbers:
		if key != "lamps" and not numbers[key].is_empty():
			var mesh = quad if key == "screen" else (box_mesh if key == "sign" else model(["shaft_notch", "shaft_chamfer", "shaft_slot", "shaft_step"][int(key[5])] if key != "shaft0" else "shaft_chamfer"))
			node.add_child(many(mesh, screen_look if key == "screen" else (sign_look if key == "sign" else walls), numbers[key]))
	node.set_meta("lamps", numbers.lamps)
	if sectors.has(s):
		sectors[s].queue_free()
	sectors[s] = node

func make_street(b, d):
	var node = Node3D.new()
	add_child(node)
	if not d.shop.is_empty():
		node.add_child(many(quad, shop_look, d.shop))
	if not d.sign.is_empty():
		node.add_child(many(box_mesh, sign_look, d.sign))
	if not d.shade.is_empty():
		var dark = many(flat, shade_look, d.shade)
		dark.layers = 1 << 18
		node.add_child(dark)
	for piece in d.parts:
		var small = many(model(piece), part_look(), d.parts[piece], 0.6)
		if piece != "highway":
			small.layers = 1 if piece in ["awning", "lamppost", "pole"] else 1 << 18
			if piece in ["pole", "bollards"]:
				small.layers |= SHADOWS
				small.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.add_child(small)
	var q = Plan.rect(b)
	var slab = MeshInstance3D.new()
	slab.mesh = BoxMesh.new()
	slab.mesh.size = Vector3(q.size.x, 0.3, q.size.y)
	slab.material_override = street_look
	slab.set_instance_shader_parameter("built", 0.0 if d.shop.is_empty() else 1.0)
	slab.position = Vector3(q.get_center().x, -0.03, q.get_center().y)
	node.add_child(slab)
	var body = StaticBody3D.new()
	d.solid.append([Vector3(q.get_center().x, 0.02, q.get_center().y), Vector3(q.size.x, 0.2, q.size.y)])
	for s in d.solid:
		var c = CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = s[1]
		c.position = s[0]
		body.add_child(c)
	node.add_child(body)
	node.set_meta("lamps", d.lamps)
	node.set_meta("shops", d.shops)
	node.set_meta("posts", d.posts)
	if streets.has(b):
		streets[b].queue_free()
	streets[b] = node

# Runs on another thread
func think(kind, at):
	lock.lock()
	var ruins = plan.ruins
	lock.unlock()
	var numbers
	if kind == "street":
		numbers = plan.street(at, ruins)
	else:
		numbers = null
		for x in 4:
			for z in 4:
				var one = plan.skyline(at * 4 + Vector2i(x, z), ruins)
				if numbers == null:
					numbers = one
				else:
					for key in one:
						numbers[key].append_array(one[key])
	lock.lock()
	done.append([kind, at, numbers])
	lock.unlock()

func ask(kind, at, now):
	var key = [kind, at]
	if waiting.has(key):
		return
	waiting[key] = true
	if now:
		think(kind, at)
	else:
		WorkerThreadPool.add_task(think.bind(kind, at))

# Buildings fell apart or were repaired: work out just those places again, and swap them in when ready
func rebuild(ruins):
	var before = plan.ruins
	lock.lock()
	plan.ruins = ruins
	lock.unlock()
	var changed = {}
	for b in before.keys() + ruins.keys():
		if before.get(b) != ruins.get(b):
			if streets.has(b) or waiting.has(["street", b]):
				changed[["street", b]] = true
			changed[["sector", Vector2i(floori(b.x / 4.0), floori(b.y / 4.0))]] = true
	for key in changed:
		if waiting.has(key):
			again[key] = true
		elif key[0] == "street" or sectors.has(key[1]):
			ask(key[0], key[1], false)

# Called every frame with the place you are at. "now" builds everything at once (used when starting or jumping).
func follow(p, now = false):
	var here = Plan.block_at(p)
	var sector = Vector2i(floori(here.x / 4.0), floori(here.y / 4.0))
	var reach = 3 if p.y < 60.0 else 4
	for x in range(-SECTOR_REACH, SECTOR_REACH + 1):
		for z in range(-SECTOR_REACH, SECTOR_REACH + 1):
			var s = sector + Vector2i(x, z)
			if not sectors.has(s) and Vector2(x, z).length() < SECTOR_REACH + 0.6:
				ask("sector", s, now)
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			var b = here + Vector2i(x, z)
			if not streets.has(b) and Vector2(x, z).length() < reach + 0.5:
				ask("street", b, now)
	while true:
		lock.lock()
		var item = done.pop_front()
		lock.unlock()
		if item == null:
			break
		waiting.erase([item[0], item[1]])
		if again.erase([item[0], item[1]]):
			ask(item[0], item[1], false)
			continue
		if item[0] == "street":
			make_street(item[1], item[2])
		else:
			make_sector(item[1], item[2])
		if not now:
			break  # one piece a frame keeps it smooth
	for s in sectors.keys():
		if Vector2(s - sector).length() > SECTOR_REACH + 1.8:
			sectors[s].queue_free()
			sectors.erase(s)
	for b in streets.keys():
		if Vector2(b - here).length() > reach + 1.8:
			streets[b].queue_free()
			streets.erase(b)
	ground.position = Vector3(snappedf(p.x, 80.0), 0, snappedf(p.z, 80.0))
	var above = p.y > 60.0
	if now or above != high_view or Vector2(p.x - last_bake.x, p.z - last_bake.z).length() > (60.0 if above else 26.0):
		high_view = above
		relight(p)

# Adds up the nearest neon lamps into the light map
func relight(p):
	last_bake = p
	map.mist.material.set_shader_parameter("strength", 0.9 if high_view else 0.30)
	for look in map.looks:
		look.set_shader_parameter("wash", 3.2 if high_view else 1.1)
	var span = Vector3(720, 300, 720) if high_view else Vector3(270, 110, 270)
	var middle = Vector3(p.x, 0, p.z - (250.0 if high_view and p.distance_to(Layout.EYE) < 60.0 else 0.0))
	var lamps = []
	for group in [streets, sectors]:
		for key in group:
			for l in group[key].get_meta("lamps"):
				var d = Vector2(l[0].x - middle.x, l[0].z - middle.z)
				if maxf(absf(d.x), absf(d.y)) < span.x * 0.5 + l[3] * 0.5 and l[0].y < span.y + 20.0 and (not high_view or l[3] > 24.0):
					lamps.append([d.length() / l[3], l])
	if high_view:
		var b = Plan.block_at(middle)
		for x in range(-5, 6):
			for z in range(-5, 6):
				var k = b + Vector2i(x, z)
				if Plan.avenue(k.x) or Plan.avenue(k.y):
					var tint = [Color(0.1, 0.62, 0.9), Color(0.95, 0.34, 0.22), Color(0.6, 0.2, 0.85)][Plan.district(k)]
					lamps.append([0.0, [Vector3(Plan.line(k.x, 0) + 40.0, 30.0, Plan.line(k.y, 1) + 40.0), tint, 130.0, 120.0]])
	lamps.sort_custom(func(a, b): return a[0] < b[0])
	map.bake(lamps.slice(0, 200).map(func(a): return a[1]), middle - Vector3(span.x / 2.0, 0, span.z / 2.0), span)

# Street lamps close to a place, nearest first
func posts_near(p):
	var list = []
	var here = Plan.block_at(p)
	for x in range(-1, 2):
		for z in range(-1, 2):
			var node = streets.get(here + Vector2i(x, z))
			if node:
				list.append_array(node.get_meta("posts"))
	list.sort_custom(func(a, b): return a.distance_squared_to(p) < b.distance_squared_to(p))
	return list

func shop_near(p):
	var node = streets.get(Plan.block_at(p))
	if node:
		for s in node.get_meta("shops"):
			if Vector2(s[0].x - p.x, s[0].z - p.z).length() < 2.6:
				return s[1]
	return -1

func react(bass, soft, kick):
	walls.set_shader_parameter("boost", 0.9 + soft * 0.45)
	sign_look.set_shader_parameter("energy", 0.92 + bass * 0.22)
	sign_look.set_shader_parameter("beat", kick)
	screen_look.set_shader_parameter("energy", 0.85 + soft * 0.35)
	screen_look.set_shader_parameter("beat", kick)
