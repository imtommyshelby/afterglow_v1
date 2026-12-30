# The dragon: how it flies around you, and its fire. Its shape comes from tools/dragon.py.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
const Plan = preload("res://city/plan.gd")
const SIZE = 5.5         # metres for one head length
const LONG = 17.0        # body length in heads, the same as in tools/dragon.py
const GAP = LONG * SIZE / 63.0
var head = Node3D.new()
var jaw
var looks = []
var spine = PackedVector3Array()
var arms = []
var fires = []
var fire_light
var eye_light
var heat = 0.0
var swoop = 0.0
var way = Vector3(0, 0, 1)
var hold = Vector3.ZERO     # where it breathes fire from
var aim = Vector3.ZERO
var held = false

func build():
	var scene = load("res://art/dragon/dragon.glb").instantiate()
	var meshes = {}
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		meshes[String(m.name)] = m.mesh
	scene.free()
	var circuits = load("res://art/dragon/circuits.png")
	var skin = shade("dragon", {"circuits": circuits, "noise_map": noise(), "size": SIZE})
	var long = shade("dragon", {"circuits": circuits, "noise_map": noise(), "size": SIZE, "body": true})
	looks = [skin, long]
	add_child(head)
	head.scale = Vector3.ONE * SIZE
	add_mesh(meshes.head, Vector3.ZERO, skin, head)
	jaw = add_mesh(meshes.jaw, Vector3(0, -0.10, 0.02), skin, head)
	var body = add_mesh(meshes.body, Vector3.ZERO, long)
	body.custom_aabb = AABB(Vector3(-1e5, -1000, -1e5), Vector3(2e5, 3000, 2e5))
	spine.resize(64)
	for k in [2.6, 8.6]:
		for side in [1.0, -1.0]:
			arms.append([add_mesh(meshes.arm, Vector3.ZERO, skin), k, side])
	# Fly for a while before anyone looks, so the body is already curled along its path
	for i in 400:
		react(-20.0 + i * 0.05, 0.0, false, Layout.EYE, Layout.EYE, Vector3.FORWARD)
	eye_light = lamp(Vector3(0, 0.25, 0.7), Color(1.0, 0.12, 0.08), 2.5, 9.0, head)
	fire_light = lamp(Vector3(0, -0.2, 3.0), Color(1.0, 0.45, 0.12), 0.0, 75.0, head)
	var tongue = ragged()
	# A white-hot jet, rolling flames around it, sparks, and smoke
	for f in [[1.1, 260, 0.62, 3.0, 44.0, 1.0, [Color(1.0, 0.62, 0.22, 0.15), Color(1, 0.30, 0.04, 0.10), Color(0.9, 0.12, 0.01, 0)]],
			[2.3, 420, 1.0, 9.0, 32.0, 6.0, [Color(1, 0.30, 0.05, 0.065), Color(0.9, 0.10, 0.01, 0.075), Color(0.30, 0.01, 0.0, 0)]],
			[0.13, 260, 1.7, 15.0, 38.0, -7.0, [Color(1, 0.7, 0.3), Color(1, 0.32, 0.05), Color(0.8, 0.1, 0, 0)]]]:
		var p = flame(f[0], f[1], f[2], f[3], f[4], f[5], f[6])
		p.position = Vector3(0, -0.13, 0.85)
		p.rotation.y = PI
		p.scale = Vector3.ONE / SIZE
		p.visibility_aabb = AABB(Vector3(-80, -80, -80), Vector3(160, 160, 160))
		p.process_material.scale_max = 2.2
		p.process_material.angle_max = 360.0
		var grow = Curve.new()
		grow.add_point(Vector2(0, 0.25))
		grow.add_point(Vector2(0.5, 1.0))
		grow.add_point(Vector2(1, 1.35))
		var ramp = CurveTexture.new()
		ramp.curve = grow
		if f[0] > 1.0:
			p.process_material.scale_curve = ramp
		if f[0] > 1.0:
			# Ragged flame shapes instead of round dots
			p.draw_pass_1.material.albedo_texture = tongue
			p.process_material.turbulence_enabled = true
			p.process_material.turbulence_noise_strength = 2.2
			p.process_material.turbulence_noise_scale = 1.6
		head.add_child(p)
		fires.append(p)

# A soft, torn puff: a round glow eaten away by noise
func ragged():
	var dots = noise().get_image()
	var image = Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d = Vector2(x - 63.5, y - 63.5).length() / 63.5
			var bite = dots.get_pixel(x * 2, y * 2).r * 0.6 + dots.get_pixel((x * 5) % 256, (y * 5) % 256).r * 0.4
			image.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.0, 0.42, (1.0 - d) * 1.25 - (1.0 - bite) * 0.95)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# The calm flight. From the balcony it circles over the city; on the street it patrols the nearest avenue above you.
func path(t, you):
	if you.y > 90.0:
		var a = t * 0.19 + 3.7
		return Vector3(you.x + 13.0 + sin(a) * 27.0, you.y + 11.0 + sin(a * 2.3) * 5.0, you.z - 66.0 + cos(a) * 24.0)
	var x = Plan.line(roundi((you.x - Plan.OFF.x) / 240.0) * 3, 0)
	var a = t * 0.15
	return Vector3(x + sin(a * 2.0) * 7.0, 40.0 + sin(a * 1.3) * 8.0, you.z - 30.0 + cos(a) * 95.0)

func react(t, kick, burning, you, eye, ahead):
	swoop = move_toward(swoop, 1.0 if burning else 0.0, 0.012)
	var ease_ = smoothstep(0.0, 1.0, swoop)
	if burning and not held:
		held = true
		# Picks its spot once, so the fire stays still when you look away
		var high = you.y > 90.0
		var flat = Vector3(ahead.x, 0, ahead.z).normalized()
		var side = flat.cross(Vector3.UP)
		hold = eye + flat * (27.0 if high else 34.0) + side * (5.0 if high else 3.0) + Vector3(0, 5.5 if high else 15.0, 0)
		aim = eye + flat * 9.0 - side * (24.0 if high else 11.0) + Vector3(0, -13.0 if high else 5.0, 0)
	if not burning:
		held = false
	var calm = path(t, you)
	var goal = calm.lerp(hold + Vector3(sin(t * 0.8), sin(t * 1.1) * 0.7, 0), ease_)
	if goal.distance_to(head.position) > 400.0:
		# You travelled by lift or jumped far away: start fresh near you
		for i in 64:
			spine[i] = goal + (calm - path(t + 1.0, you)).normalized() * GAP * i
		head.position = goal
	var last = head.position
	head.position = last.lerp(goal, 0.06 if burning else 0.09)
	var look = head.position - last
	if burning and ease_ > 0.25:
		look = aim + Vector3(sin(t * 1.3) * 5.0, sin(t * 0.9) * 2.0, 0) - head.position
	if look.length() > 0.001:
		way = way.slerp(look.normalized(), 0.05).normalized() if way.dot(look.normalized()) > -0.98 else look.normalized()
	# The snout hangs a little, as if it is always looking down at the streets
	var nose = (way + Vector3(0, -0.28 * (1.0 - ease_), 0)).normalized()
	var x = Vector3.UP.cross(nose).normalized()
	head.basis = Basis(x, nose.cross(x), nose).scaled(Vector3.ONE * SIZE)
	jaw.rotation.x = lerpf(jaw.rotation.x, (0.52 + sin(t * 17.0) * 0.02) if heat > 0.4 else 0.07 + 0.05 * sin(t * 0.7), 0.12)
	# The body follows like a chain, with a slow swimming wave
	spine[0] = head.position - nose * SIZE * 0.36
	spine[1] = spine[0] - (nose + Vector3(0, -0.35, 0)).normalized() * GAP
	for i in range(2, 64):
		var pull = spine[i] - spine[i - 1]
		var wave = Vector3(sin(t * 1.1 - i * 0.22), cos(t * 0.9 - i * 0.27) * 1.2 + 0.18, cos(t * 1.0 - i * 0.2)) * 0.035
		spine[i] = spine[i - 1] + (pull.normalized() + wave).normalized() * GAP
	looks[1].set_shader_parameter("spine", spine)
	for a in arms:
		var u = a[1] / LONG * 63.0
		var i = int(u)
		var p = spine[i].lerp(spine[i + 1], u - i)
		var z = (spine[i - 1] - spine[i + 1]).normalized()
		var side = Vector3.UP.cross(z).normalized()
		var up = z.cross(side)
		var swing = Basis(Vector3.RIGHT, sin(t * 0.9 + a[1] + a[2]) * 0.22 + 0.25)
		a[0].transform = Transform3D(Basis(side, up, z) * swing * Basis.from_scale(Vector3(a[2], 1, 1)) * SIZE * 1.05, p + (side * a[2] * 0.36 - up * 0.10) * SIZE)
	heat = move_toward(heat, 1.0 if burning and ease_ > 0.35 else 0.0, 0.03 if burning else 0.02)
	for look_ in looks:
		look_.set_shader_parameter("glow", 0.45 + kick * 0.7 + heat * 0.6)
		look_.set_shader_parameter("heat", heat)
	for f in fires:
		f.emitting = burning and heat > 0.3
	if fire_light: fire_light.light_energy = heat * (15.0 + sin(t * 5.0) * 1.5)
