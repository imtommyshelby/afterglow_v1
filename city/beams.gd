# Searchlights on far rooftops. They only appear when a song is in one of its big parts, and turn slowly with the beat.
extends "res://city/part.gd"

const Plan = preload("res://city/plan.gd")
const SPOTS = [Vector2i(-2, -3), Vector2i(1, -3), Vector2i(3, -4), Vector2i(-1, -5), Vector2i(3, 3), Vector2i(-3, 3)]
const TINTS = ["2fe0ff", "ff3f9a", "7a5aff", "ff3f9a", "2fe0ff", "7a5aff"]
var beams
var look
var power = 0.0

func build():
	look = shade("beam", {})
	var cone = CylinderMesh.new()
	cone.bottom_radius = 0.8
	cone.top_radius = 13.0
	cone.height = 300.0
	cone.radial_segments = 24
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = cone
	mm.instance_count = SPOTS.size()
	beams = MultiMeshInstance3D.new()
	beams.multimesh = mm
	beams.material_override = look
	beams.layers = 1 << 18   # not in the wet floor mirror
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 900, 2e5))
	for i in SPOTS.size():
		mm.set_instance_color(i, Color(TINTS[i]).srgb_to_linear())
	add_child(beams)

func react(delta, ear, eye):
	power = lerpf(power, smoothstep(0.55, 0.95, ear.energy) * ear.awake, 1.0 - exp(-delta * 1.2))
	beams.visible = power > 0.01
	if not beams.visible:
		return
	look.set_shader_parameter("power", power * 0.34)
	var here = Plan.block_at(eye)
	for i in SPOTS.size():
		var b = here + SPOTS[i]
		var foot = Vector3(Plan.line(b.x, 0) + 40.0, 95.0, Plan.line(b.y, 1) + 40.0)
		# One slow swing every 16 beats
		var a = ear.clock * TAU / 16.0 + i * 1.7
		var turn = Basis(Vector3.RIGHT, sin(a) * 0.42) * Basis(Vector3.BACK, cos(a * 0.5 + i) * 0.50)
		beams.multimesh.set_instance_transform(i, Transform3D(turn, foot + turn.y * 150.0))
