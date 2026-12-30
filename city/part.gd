# Shared tools for every part of the city: colors, materials, simple shapes, lights, text.
extends Node3D

const PINK = Color(1.0, 0.2, 0.55)
const TEAL = Color(0.15, 0.85, 1.0)
const AMBER = Color(1.0, 0.65, 0.25)
const VIOLET = Color(0.55, 0.2, 1.0)

static var kana
static var models = {}
static var metal
static var noise_map
static var lamps = []

# Seamless noise used for dirt, wet patches and the color of each district
func noise():
	if not noise_map:
		var n = FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.012
		n.fractal_octaves = 5
		noise_map = ImageTexture.create_from_image(with_mipmaps(n.get_seamless_image(256, 256)))
	return noise_map

func with_mipmaps(image):
	image.generate_mipmaps()
	return image

# A close-up surface painted by tools/surfaces.py
func surface(kind):
	return load("res://art/surfaces/%s.png" % kind)

# A piece modelled in Blender (tools/blender/parts.py)
func model(piece):
	if models.is_empty():
		var scene = load("res://city/models/parts.glb").instantiate()
		for m in scene.find_children("*", "MeshInstance3D", true, false):
			models[String(m.name)] = m.mesh
		scene.free()
	return models[piece]

func part_look():
	if not metal:
		metal = shade("part", {"noise_map": noise(), "metal_map": surface("metal")})
	return metal

const SHADOWS = 1 << 19   # layer of the things that cast shadows. No camera draws this layer by itself

# Many copies of one mesh, drawn together
func copies(mesh, material, transforms, custom = []):
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if custom:
			mm.set_instance_custom_data(i, custom[i])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	add_child(node)
	return node

func mat(color, emit = 0.0, metal = 0.0, rough = 0.8):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m

func neon(color):
	return mat(color, 2.5)

func shade(file, params = {}):
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % file)
	for key in params:
		m.set_shader_parameter(key, params[key])
	return m

func add_mesh(mesh, at, material, parent = null):
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = at
	(parent if parent else self).add_child(n)
	return n

func box(at, size, material, parent = null):
	var m = BoxMesh.new()
	m.size = size
	return add_mesh(m, at, material, parent)

func ball(at, radius, material, parent = null):
	var m = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return add_mesh(m, at, material, parent)

func cyl(at, top, bottom, height, material, parent = null):
	var m = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	return add_mesh(m, at, material, parent)

func spike(parent, at, dir, length, width, material):
	var d = dir.normalized()
	var n = cyl(at + d * length * 0.5, 0.0, width, length, material, parent)
	n.quaternion = Quaternion(Vector3.UP, d)
	return n

func lamp(at, color, energy, reach, parent = null):
	var l = OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	(parent if parent else self).add_child(l)
	return l

# A fixed neon light. light_map.gd adds it to the buildings and the mist once at startup,
# so it costs nothing while the city is running.
func glow(parent, at, color, energy, reach):
	lamps.append([at if parent == self else parent.global_transform * at, color, energy, reach])

func words(text, at, color, size, parent = null):
	var l = Label3D.new()
	if not kana:
		kana = SystemFont.new()
		kana.font_weight = 700
		kana.font_names = PackedStringArray(["Hiragino Sans", "Noto Sans CJK JP", "Yu Gothic"])
	l.font = kana
	l.text = text
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = color.lightened(0.25)
	l.outline_size = 0
	l.position = at
	(parent if parent else self).add_child(l)
	return l

func soft_dot():
	var g = Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var tex = GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex

func flame(size, amount, life, spread, speed, gravity, colors):
	var m = mat(Color(2.5, 2.0, 1.5))
	m.albedo_texture = soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	var quad = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = m
	var ramp = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray(colors)
	var tex = GradientTexture1D.new()
	tex.gradient = ramp
	var pm = ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0, -1)
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.6
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, gravity, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	pm.color_ramp = tex
	var p = GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.process_material = pm
	p.draw_pass_1 = quad
	p.visibility_aabb = AABB(Vector3(-50, -30, -50), Vector3(100, 60, 100))
	p.emitting = false
	return p
