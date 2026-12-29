# Rain and fireworks.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
var fireworks

func build():
	var drop = BoxMesh.new()
	drop.size = Vector3(0.012, 0.6, 0.012)
	var water = mat(Color(0.55, 0.7, 1.0, 0.14))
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
	rain.amount = 3000
	rain.lifetime = 1.1
	rain.preprocess = 1.5
	rain.position = Layout.EYE + Vector3(0, 14, -24)
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.visibility_aabb = AABB(Vector3(-40, -40, -50), Vector3(80, 50, 100))
	add_child(rain)
	haze()
	fireworks = flame(1.6, 260, 2.2, 180.0, 34.0, -9.0, [Color.WHITE, TEAL, Color(1, 0.2, 0.5, 0)])
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	add_child(fireworks)

# Soft pools of light in the haze between buildings: across, down, distance, size, color
func haze():
	var pools = [
		[0.655, 0.80, 75.0, 60.0, Color(0.05, 0.20, 0.30)],
		[0.60, 0.70, 215.0, 170.0, Color(0.035, 0.13, 0.19)],
		[0.44, 0.92, 170.0, 120.0, Color(0.05, 0.19, 0.25)],
		[0.27, 0.80, 175.0, 130.0, Color(0.09, 0.08, 0.20)],
		[0.88, 0.62, 230.0, 170.0, Color(0.03, 0.13, 0.18)],
		[0.50, 0.50, 410.0, 420.0, Color(0.02, 0.075, 0.11)],
	]
	for p in pools:
		var m = mat(p[4])
		m.albedo_texture = soft_dot()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 30.0
		var quad = QuadMesh.new()
		quad.size = Vector2(p[3], p[3] * 0.7)
		add_mesh(quad, Layout.spot(p[0], p[1], p[2]), m)

func burst():
	if not fireworks.emitting:
		fireworks.position = Layout.spot(randf_range(0.2, 0.9), randf_range(0.15, 0.4), 150.0)
		fireworks.restart()
