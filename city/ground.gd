# Street level and the distant hills, made with the Terrain3D plugin.
extends "res://city/part.gd"

const STEP = 16.0
const SIZE = 512
var terrain

func build():
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.free_editor_textures = false
	terrain.vertex_spacing = STEP
	add_child(terrain)
	terrain.set_camera(get_viewport().get_camera_3d())
	terrain.collision.mode = 0
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.show_checkered = false
	terrain.assets.set_texture_asset(0, dark_ground())
	var noise = FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.012
	var map = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RF)
	for x in SIZE:
		for z in SIZE:
			var away = Vector2(x - SIZE / 2.0, z - SIZE / 2.0).length() * STEP
			var hill = 0.45 + 0.55 * noise.get_noise_2d(x, z)
			map.set_pixel(x, z, Color(hill * smoothstep(1700.0, 3600.0, away), 0, 0))
	terrain.region_size = SIZE
	terrain.data.import_images([map, null, null], Vector3(-1, 0, -1) * SIZE * STEP / 2.0, 0.0, 620.0)

func dark_ground():
	var color = Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	color.fill(Color(0.03, 0.035, 0.05, 0.5))
	var bumps = Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	bumps.fill(Color(0.5, 0.5, 1.0, 0.6))
	var t = Terrain3DTextureAsset.new()
	t.name = "Ground"
	t.albedo_texture = ImageTexture.create_from_image(color)
	t.normal_texture = ImageTexture.create_from_image(bumps)
	return t
