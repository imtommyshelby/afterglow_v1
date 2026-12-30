# Soft shadows under everything that moves. Every part adds its own spots each frame.
extends "res://city/part.gd"

const MOST = 260
var spots
var count = 0

func build():
	var flat = PlaneMesh.new()
	flat.size = Vector2(1, 1)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = flat
	mm.instance_count = MOST
	spots = MultiMeshInstance3D.new()
	spots.multimesh = mm
	spots.material_override = shade("shade")
	spots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spots.layers = 1 << 18
	spots.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 900, 2e5))
	add_child(spots)

func begin():
	count = 0

func spot(at, size, turn = 0.0, dark = 0.8):
	if count < MOST:
		spots.multimesh.set_instance_transform(count, Transform3D(Basis(Vector3.UP, turn).scaled_local(Vector3(size.x, 1, size.y)), at + Vector3(0, 0.025, 0)))
		spots.multimesh.set_instance_custom_data(count, Color(dark, 0, 0))
		count += 1

func end():
	spots.multimesh.visible_instance_count = count
