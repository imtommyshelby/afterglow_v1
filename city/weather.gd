# Rain and fireworks.
extends "res://city/part.gd"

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
	rain.position = Vector3(0, 22, -20)
	rain.process_material = pm
	rain.draw_pass_1 = drop
	rain.visibility_aabb = AABB(Vector3(-40, -40, -50), Vector3(80, 50, 100))
	add_child(rain)
	fireworks = flame(0.35, 260, 1.6, 180.0, 9.0, -4.0, [Color.WHITE, TEAL, Color(1, 0.2, 0.5, 0)])
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	add_child(fireworks)

func burst():
	if not fireworks.emitting:
		fireworks.position = Vector3(randf_range(-12.0, 12.0), randf_range(12.0, 20.0), -34.0)
		fireworks.restart()
