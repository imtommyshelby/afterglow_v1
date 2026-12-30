# Rain, steam and fireworks.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
var fireworks
var rain
var glitter              # drops that catch the light: the high notes
var glitter_look
var share = 1.0          # how much rain the graphics settings allow
var puffs = []
const Plan = preload("res://city/plan.gd")

func build():
	var drop = BoxMesh.new()
	drop.size = Vector3(0.008, 0.75, 0.008)
	var water = mat(Color(0.6, 0.75, 0.85, 0.07))
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = water
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 0.5, 40)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 1.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 28.0
	pm.gravity = Vector3.ZERO
	rain = GPUParticles3D.new()
	rain.amount = 3500
	rain.lifetime = 1.1
	rain.preprocess = 1.5
	rain.position = Layout.EYE + Vector3(0, 14, -24)
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.visibility_aabb = AABB(Vector3(-40, -40, -50), Vector3(80, 50, 100))
	add_child(rain)
	var bright = BoxMesh.new()
	bright.size = Vector3(0.014, 0.42, 0.014)
	glitter_look = mat(Color(0.65, 0.92, 1.0, 0.0))
	glitter_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glitter_look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glitter_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glitter_look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # drops right in front of your eyes would be huge
	glitter_look.distance_fade_min_distance = 3.0
	glitter_look.distance_fade_max_distance = 9.0
	bright.material = glitter_look
	glitter = GPUParticles3D.new()
	glitter.amount = 420
	glitter.lifetime = 1.1
	glitter.preprocess = 1.5
	glitter.process_material = pm
	glitter.draw_pass_1 = bright
	glitter.visibility_aabb = rain.visibility_aabb
	add_child(glitter)
	steam()
	fireworks = flame(1.6, 260, 2.2, 180.0, 34.0, -9.0, [Color(1.0, 0.55, 0.75), TEAL, Color(1, 0.2, 0.5, 0)])
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	add_child(fireworks)

# Steam drifting up from vents and rooftops below us
func steam():
	var m = mat(Color(0.16, 0.26, 0.32, 0.09))
	m.albedo_texture = soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 6.0
	var quad = QuadMesh.new()
	quad.size = Vector2(5, 5)
	quad.material = m
	var fade = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	var ramp = GradientTexture1D.new()
	ramp.gradient = fade
	for i in 5:
		var pm = ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.8, 0.2, 0.8)
		pm.direction = Vector3(0.25, 1, 0)
		pm.spread = 14.0
		pm.initial_velocity_min = 0.8
		pm.initial_velocity_max = 1.8
		pm.gravity = Vector3(0.4, 0.1, 0)
		pm.angle_max = 360.0
		pm.scale_min = 0.5
		pm.scale_max = 1.4
		pm.color_ramp = ramp
		var puff = GPUParticles3D.new()
		puff.amount = 14
		puff.lifetime = 6.0
		puff.preprocess = 6.0
		puff.process_material = pm
		puff.draw_pass_1 = quad
		puffs.append(puff)
		puff.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 70, 60))
		add_child(puff)

func burst():
	if not fireworks.emitting:
		var c = get_viewport().get_camera_3d()
		var way = c.global_basis * Vector3(randf_range(-0.5, 0.5), 0, -1)
		fireworks.global_position = c.global_position + Vector3(way.x, 0, way.z).normalized() * 150.0 + Vector3(0, randf_range(40, 70), 0)
		fireworks.restart()

# Calm parts: a light drizzle and thin steam. Big parts: heavy rain and thick, quick steam. Highs make the rain glitter
func react(ear):
	var big = lerpf(1.0, 0.30 + 0.70 * ear.energy, ear.awake)
	rain.amount_ratio = share * big
	glitter_look.albedo_color.a = ear.highs * ear.awake * 0.55
	glitter.visible = ear.awake > 0.01
	for puff in puffs:
		puff.speed_scale = lerpf(1.0, 0.55 + ear.energy * 0.9 + ear.bass * 0.3, ear.awake)

# Rain falls around the camera. Steam rises from the street nearby.
func follow(eye):
	rain.global_position = eye + Vector3(0, 9, 0)
	glitter.global_position = rain.global_position
	var b = Plan.block_at(eye)
	for i in puffs.size():
		var k = b + [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, -1)][i]
		var p = Vector3(Plan.line(k.x, 0) + 4.0, 0.2, Plan.line(k.y, 1) + (22.0 if i % 2 else -22.0))
		if puffs[i].position != p:
			puffs[i].position = p
