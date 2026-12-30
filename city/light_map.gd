# Works out the neon lighting around you once in a while, so buildings do not have to add up every lamp
# 60 times a second. The result is a 3D grid of light that walls, streets, people and mist all read.
extends SubViewport

var looks = []
var sum
var mist

func start(list):
	size = Vector2i(2048, 512)
	use_hdr_2d = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var sheet = ColorRect.new()
	sheet.size = size
	sum = ShaderMaterial.new()
	sum.shader = load("res://shaders/light_map.gdshader")
	sheet.material = sum
	add_child(sheet)
	mist = FogVolume.new()
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist.material = ShaderMaterial.new()
	mist.material.shader = load("res://shaders/mist.gdshader")
	add_sibling.call_deferred(mist)
	looks = list + [mist.material]
	for look in looks:
		look.set_shader_parameter("light_map", get_texture())

# Lights something that was made after the city
func join(look):
	looks.append(look)
	look.set_shader_parameter("light_map", get_texture())
	look.set_shader_parameter("map_corner", mist.position - mist.size / 2.0)
	look.set_shader_parameter("map_size", mist.size)

# Each lamp is [place, color, strength, reach]
func bake(lamps, corner, span):
	var where = PackedVector4Array()
	var shine = PackedVector4Array()
	for l in lamps:
		var c = l[1].srgb_to_linear() * l[2]
		where.append(Vector4(l[0].x, l[0].y, l[0].z, l[3]))
		shine.append(Vector4(c.r, c.g, c.b, 0))
	where.resize(200)
	shine.resize(200)
	for v in [["lights", where], ["colors", shine], ["count", lamps.size()], ["corner", corner], ["size", span]]:
		sum.set_shader_parameter(v[0], v[1])
	for look in looks:
		look.set_shader_parameter("map_corner", corner)
		look.set_shader_parameter("map_size", span)
	mist.size = span
	mist.position = corner + span / 2.0
	render_target_update_mode = SubViewport.UPDATE_ONCE
