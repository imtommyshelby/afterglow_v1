# The light of the whole scene: haze, mist, bloom and film-like color.
extends RefCounted

const HAZE = Color(0.13, 0.27, 0.34)

static func night():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = HAZE.darkened(0.1)
	# Wet surfaces reflect this blurred neon skyline
	var sky = Sky.new()
	sky.sky_material = ShaderMaterial.new()
	sky.sky_material.shader = load("res://shaders/night_sky.gdshader")
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.55, 0.68)
	env.ambient_light_energy = 0.07
	# Far towers dissolve into teal haze, and mist gathers towards the street
	env.fog_enabled = true
	env.fog_light_color = HAZE
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.94
	env.fog_depth_begin = 55.0
	env.fog_depth_end = 1150.0
	env.fog_depth_curve = 0.78
	env.fog_height = 45.0
	env.fog_height_density = 0.010
	env.fog_sky_affect = 0.0
	# Mist that catches the color of nearby lights
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0008
	env.volumetric_fog_albedo = Color(0.75, 0.9, 1.0)
	env.volumetric_fog_length = 420.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_anisotropy = 0.3
	env.volumetric_fog_ambient_inject = 0.0
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.8
	env.glow_strength = 1.0
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for level in [[1, 0.6], [2, 0.8], [3, 1.0], [4, 0.9], [5, 0.7], [6, 0.45], [7, 0.0]]:
		env.set("glow_levels/%d" % level[0], level[1])
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.16
	return env
