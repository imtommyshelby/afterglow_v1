# Works out the fixed neon lighting once, so buildings do not have to add up every lamp 60 times a second.
extends SubViewport

const CORNER = Vector3(-260, 0, -460)
const SPAN = Vector3(520, 320, 440)

func bake(lamps, looks):
	size = Vector2i(1536, 432)
	use_hdr_2d = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var where = PackedVector4Array()
	var shine = PackedVector4Array()
	for l in lamps.slice(0, 96):
		var c = l[1].srgb_to_linear() * l[2]
		where.append(Vector4(l[0].x, l[0].y, l[0].z, l[3]))
		shine.append(Vector4(c.r, c.g, c.b, 0))
	var count = where.size()
	where.resize(96)
	shine.resize(96)
	var sheet = ColorRect.new()
	sheet.size = size
	var m = ShaderMaterial.new()
	m.shader = load("res://shaders/light_map.gdshader")
	for v in [["lights", where], ["colors", shine], ["count", count], ["corner", CORNER], ["size", SPAN]]:
		m.set_shader_parameter(v[0], v[1])
	sheet.material = m
	add_child(sheet)
	var mist = FogVolume.new()
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist.size = SPAN
	mist.position = CORNER + SPAN / 2.0
	mist.material = ShaderMaterial.new()
	mist.material.shader = load("res://shaders/mist.gdshader")
	add_sibling(mist)
	for look in looks + [mist.material]:
		look.set_shader_parameter("light_map", get_texture())
		look.set_shader_parameter("map_corner", CORNER)
		look.set_shader_parameter("map_size", SPAN)
