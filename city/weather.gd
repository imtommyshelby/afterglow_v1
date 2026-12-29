# Rain, steam and fireworks.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
var fireworks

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
	var rain = GPUParticles3D.new()
	rain.amount = 3500
	rain.lifetime = 1.1
	rain.preprocess = 1.5
	rain.position = Layout.EYE + Vector3(0, 14, -24)
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.visibility_aabb = AABB(Vector3(-40, -40, -50), Vector3(80, 50, 100))
	add_child(rain)
	steam()
	canyon()
	fireworks = flame(1.6, 260, 2.2, 180.0, 34.0, -9.0, [Color.WHITE, TEAL, Color(1, 0.2, 0.5, 0)])
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	add_child(fireworks)

# Pools of colored light deep between the towers, caught by the mist: across, down, distance, color, strength, reach
func canyon():
	var pools = [
		[0.63, 0.86, 120.0, Color(0.12, 0.55, 0.85), 260.0, 110.0],
		[0.53, 0.80, 260.0, Color(0.10, 0.60, 0.85), 420.0, 170.0],
		[0.37, 0.74, 230.0, Color(0.60, 0.18, 0.55), 200.0, 140.0],
		[0.22, 0.88, 130.0, Color(0.95, 0.40, 0.22), 110.0, 80.0],
		[0.86, 0.60, 210.0, Color(0.10, 0.65, 0.80), 260.0, 130.0],
		[0.58, 0.52, 380.0, Color(0.12, 0.45, 0.70), 420.0, 220.0],
	]
	for p in pools:
		glow(self, Layout.spot(p[0], p[1], p[2]), p[3], p[4], p[5])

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
	quad.size = Vector2(16, 16)
	quad.material = m
	var fade = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	var ramp = GradientTexture1D.new()
	ramp.gradient = fade
	for p in [[0.36, 0.86, 120.0], [0.53, 0.90, 95.0], [0.19, 0.76, 130.0], [0.80, 0.80, 140.0]]:
		var pm = ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(3, 1, 3)
		pm.direction = Vector3(0.25, 1, 0)
		pm.spread = 14.0
		pm.initial_velocity_min = 2.0
		pm.initial_velocity_max = 4.5
		pm.gravity = Vector3(0.4, 0.1, 0)
		pm.angle_max = 360.0
		pm.scale_min = 0.5
		pm.scale_max = 1.4
		pm.color_ramp = ramp
		var puff = GPUParticles3D.new()
		puff.amount = 14
		puff.lifetime = 9.0
		puff.preprocess = 9.0
		puff.process_material = pm
		puff.draw_pass_1 = quad
		puff.position = Layout.spot(p[0], p[1], p[2])
		puff.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 70, 60))
		add_child(puff)

func burst():
	if not fireworks.emitting:
		fireworks.position = Layout.spot(randf_range(0.2, 0.9), randf_range(0.15, 0.4), 150.0)
		fireworks.restart()
