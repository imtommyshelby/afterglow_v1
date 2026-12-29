# Hundreds of small street signs, placed on the building faces.
extends "res://city/part.gd"

const Layout = preload("res://city/layout.gd")
var buildings
var clear = []

func build():
	var colors = [TEAL, TEAL, PINK, VIOLET, AMBER, Color(0.25, 0.5, 1.0), Color(0.2, 1.0, 0.6), Color(1.0, 0.15, 0.1)]
	var spots = []
	var list = ["ラーメン", "酒場", "電脳", "寿司", "夢幻", "薬局", "雷神", "ホテル", "銭湯", "花火", "NOODLE", "SYNTH", "KOI", "NEKO24"]
	var near = buildings.faces.filter(func(f): return f[3] > -420.0)
	for i in 420:
		var f = near.pick_random()
		var yaw = f[1]
		var n = Vector3(sin(yaw), 0, cos(yaw))
		var side = Vector3(n.z, 0, -n.x)
		var tall = randf() < 0.6
		var big = clampf(-f[3] / 90.0, 0.8, 3.0)
		var size = (Vector2(randf_range(0.8, 1.4), randf_range(3.0, 8.0)) if tall else Vector2(randf_range(2.0, 5.0), randf_range(0.8, 1.8))) * big
		size.x = min(size.x, f[2] * 0.8)
		var at = f[0] + n * 0.4 + side * randf_range(-0.4, 0.4) * (f[2] - size.x) - Vector3(0, size.y + randf_range(2.0, max(12.0, f[0].y - 40.0)), 0)
		var far = -at.z
		var v = Layout.HORIZON - Layout.down(at.y - Layout.EYE.y, far)
		if Layout.covers(clear, 0.5 + Layout.across(at.x, far), v, far, Layout.across(size.x, far) + 0.004, false):
			continue
		var color = colors.pick_random()
		var named = i % 8 == 0
		color.a = 0.0 if named else 1.0
		if i % 9 == 0 and far < 260.0:
			glow(self, at + n * (6.0 + 3.0 * big), color, 11.0 * big, 16.0 + 10.0 * big)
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
