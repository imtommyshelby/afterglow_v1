# Hundreds of small street signs, placed on the building faces.
extends "res://city/part.gd"

var buildings

func build():
	var colors = [TEAL, TEAL, PINK, VIOLET, AMBER, Color(0.25, 0.5, 1.0), Color(0.2, 1.0, 0.6), Color(1.0, 0.15, 0.1)]
	var spots = []
	var list = ["ラーメン", "酒場", "電脳", "寿司", "夢幻", "薬局", "雷神", "ホテル", "銭湯", "花火", "NOODLE", "SYNTH", "KOI", "NEKO24"]
	var near = buildings.faces.filter(func(f): return f[0].z > -100.0)
	for i in 900:
		var f = near.pick_random()
		var n = f[1]
		var side = Vector3(n.z, 0, -n.x)
		var tall = randf() < 0.6
		var size = Vector2(randf_range(0.5, 1.0), randf_range(2.0, 6.0)) if tall else Vector2(randf_range(1.5, 4.0), randf_range(0.5, 1.5))
		var at = f[0] + n * (f[2] * 0.5 + 0.2) + side * randf_range(-0.45, 0.45) * f[2] - Vector3(0, randf_range(1.0, 45.0), 0)
		var yaw = atan2(n.x, n.z)
		var color = colors.pick_random()
		var named = i % 5 == 0
		color.a = 0.0 if named else 1.0
		spots.append([Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, size.y, 1)), at), color])
		if named:
			var word = list.pick_random()
			var high = min(size.x * 0.85, size.y / word.length() * 0.75) if tall else min(size.y * 0.7, size.x / word.length())
			var label = words("\n".join(word.split("")) if tall else word, at + n * 0.1, color, high)
			label.rotation.y = yaw
	var quad = QuadMesh.new()
	quad.material = shade("sign_panel")
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	for k in spots.size():
		mm.set_instance_transform(k, spots[k][0])
		mm.set_instance_color(k, spots[k][1])
	var node = MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
	for y in [4.0, -18.0]:
		box(Vector3(0, y, -72), Vector3(130, 0.9, 3), mat(Color(0.03, 0.03, 0.07), 0.0, 0.8, 0.3))
		box(Vector3(0, y + 0.6, -70.4), Vector3(130, 0.12, 0.12), neon(PINK if y > 0 else VIOLET))
